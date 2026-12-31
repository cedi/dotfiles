#!/bin/bash
# Phase 1 of docs/nix-migration.md on one Mac: install Nix, build the Mac's
# nix-darwin system, activate it, and make fish from Nix the login shell.
#
# Runs as root and detached from the terminal, so it can finish unattended
# after a single password prompt:
#
#   sudo -v && (sudo nohup /bin/bash ~/.dotfiles/nix/bootstrap-darwin.sh <host> <user> \
#     > ~/nix-bootstrap.log 2>&1 < /dev/null &)
#
# Options, after <user>:
#   --flake <dir>       the checkout that has the Mac's configuration, if it
#                       isn't ~/.dotfiles
#   --ca-bundle <file>  write the System keychain's CA roots to <file> and have
#                       Nix use it, for a network that intercepts TLS. The
#                       configuration must set nix.settings.ssl-cert-file to it.
#
# Re-running is safe: finished steps are skipped.
set -euo pipefail
trap '' HUP

HOST="${1:?host}"
USER_NAME="${2:?user}"
USER_HOME="/Users/$USER_NAME"
FLAKE="$USER_HOME/.dotfiles"
CA_BUNDLE=""
shift 2
while (($#)); do
  case "$1" in
    --flake) FLAKE="${2:?--flake needs a directory}" ;;
    --ca-bundle) CA_BUNDLE="${2:?--ca-bundle needs a file}" ;;
    *)
      echo "unknown option: $1" >&2
      exit 1
      ;;
  esac
  shift 2
done
SYSTEM_LINK="/tmp/nix-bootstrap-$HOST-system"
BASE_PATH="/nix/var/nix/profiles/default/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export NIX_CONFIG="experimental-features = nix-command flakes"

log() { printf '\n==> %s  %s\n' "$(date +%T)" "$*"; }
as_user() { sudo -u "$USER_NAME" -H env PATH="$BASE_PATH" NIX_CONFIG="$NIX_CONFIG" HOMEBREW_NO_AUTO_UPDATE=1 "$@"; }
on_error() {
  echo
  echo "!! FAILED at line $1. Nothing was rolled back."
  echo "!! /etc files moved aside are at <file>.before-nix-darwin; move them back to undo that step."
  echo "!! Re-running this script resumes after the steps that finished."
}
trap 'on_error $LINENO' ERR

[[ "$(id -u)" == 0 ]] || {
  echo "run with sudo" >&2
  exit 1
}

log "preflight on $(scutil --get LocalHostName) for $HOST / $USER_NAME"
scutil --get HostName >/dev/null 2>&1 || scutil --set HostName "$HOST" # NixOS/nix-installer#231
echo "HostName: $(scutil --get HostName)  FileVault: $(fdesetup isactive || true)"
test -d "$FLAKE" && test -f "$FLAKE/flake.nix"
as_user git -C "$FLAKE" log --oneline -1

if [[ -n "$CA_BUNDLE" ]]; then
  log "CA bundle with the System keychain's roots at $CA_BUNDLE"
  mkdir -p "$(dirname "$CA_BUNDLE")"
  security find-certificate -a -p /Library/Keychains/System.keychain \
    /System/Library/Keychains/SystemRootCertificates.keychain >"$CA_BUNDLE"
  grep -c 'BEGIN CERTIFICATE' "$CA_BUNDLE"
  export NIX_SSL_CERT_FILE="$CA_BUNDLE"
fi

if [[ ! -x /nix/var/nix/profiles/default/bin/nix ]]; then
  log "installing Nix (official installer, encrypted store volume: NixOS/nix-installer#270)"
  extra=()
  [[ -n "$CA_BUNDLE" ]] && extra+=(--ssl-cert-file "$CA_BUNDLE")
  curl -sSfL https://channels.nixos.org/nix-latest/nix-installer |
    sh -s -- install macos --encrypt true --no-confirm ${extra[@]+"${extra[@]}"}
else
  log "Nix already installed: $(/nix/var/nix/profiles/default/bin/nix --version)"
fi
# shellcheck disable=SC1091
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
diskutil info /nix | grep -E 'FileVault|Encrypted' || true

log "building darwinConfigurations.$HOST as $USER_NAME"
rm -f "$SYSTEM_LINK"
as_user nix build --print-build-logs "$FLAKE#darwinConfigurations.$HOST.system" -o "$SYSTEM_LINK"
SYSTEM="$(readlink "$SYSTEM_LINK")"
echo "system: $SYSTEM"

log "moving aside the /etc files nix-darwin takes over"
# nix.custom.conf is the installer's record of its flags (here only
# --ssl-cert-file, which the configuration sets too); nix-darwin refuses to
# activate while it exists.
for f in /etc/bashrc /etc/zshrc /etc/zprofile /etc/zshenv /etc/shells /etc/nix/nix.conf /etc/nix/nix.custom.conf /etc/pam.d/sudo_local; do
  if [[ -e "$f" && ! -L "$f" ]]; then
    mv -v "$f" "$f.before-nix-darwin"
  fi
done

log "activating"
nix-env -p /nix/var/nix/profiles/system --set "$SYSTEM"
# nix-darwin checks /etc before it changes anything and refuses to overwrite
# files it doesn't recognise. Move exactly the ones it names aside and retry.
for attempt in 1 2 3; do
  if out="$("$SYSTEM/activate" 2>&1)"; then
    echo "$out"
    break
  fi
  echo "$out"
  if ((attempt == 3)) || ! grep -q 'Unexpected files in /etc' <<<"$out"; then
    false # activation failed for another reason: stop (ERR trap)
  fi
  while read -r f; do
    if [[ -e "$f" && ! -L "$f" ]]; then
      mv -v "$f" "$f.before-nix-darwin"
    fi
  done < <(sed -n '/would be overwritten/,/Please check/p' <<<"$out" | grep -oE '/etc/[^[:space:]]+')
done

log "login shell"
chsh -s /run/current-system/sw/bin/fish "$USER_NAME"
dscl . -read "/Users/$USER_NAME" UserShell

log "checks"
sudo -u "$USER_NAME" -H /run/current-system/sw/bin/fish -l -c \
  'for t in fish nvim git kubectl git-tool sigil mise brew; printf "%-9s %s\n" $t (command -s $t); end'
/run/current-system/sw/bin/darwin-rebuild --list-generations 2>/dev/null | tail -2 || true

log "PHASE1-DONE"
