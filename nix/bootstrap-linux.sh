#!/bin/bash
# The Linux boxes' counterpart of bootstrap-darwin.sh. Run as root, by Buckle's
# dotfiles module (SpechtLabs/homelab) or by hand:
#
#   sudo bash ~/.dotfiles/nix/bootstrap-linux.sh <user> [server|core]
#
# Installs Nix (multi-user, systemd) if it's missing, activates
# homeConfigurations.<preset>-<user>-<arch> for <user>, links the config files
# with stow, and removes the per-user tools install_linux.sh used to put in
# ~/.local/bin and ~/.cargo/bin. System-level leftovers (its apt repositories
# and packages, /usr/local/bin) are the dotfiles module's job.
#
# Safe to re-run: every step checks before it acts.
set -euo pipefail

USER_NAME="${1:?user}"
PRESET="${2:-server}"
HOME_DIR="$(getent passwd "$USER_NAME" | cut -d: -f6)"
FLAKE="$HOME_DIR/.dotfiles"
CONFIG="$PRESET-$USER_NAME-$(uname -m)"
NIX_BIN=/nix/var/nix/profiles/default/bin
export NIX_CONFIG="experimental-features = nix-command flakes"

log() { printf '\n==> %s  %s\n' "$(date +%T)" "$*"; }
as_user() {
  sudo -u "$USER_NAME" -H env -C "$FLAKE" \
    PATH="$HOME_DIR/.nix-profile/bin:$NIX_BIN:/usr/bin:/bin" NIX_CONFIG="$NIX_CONFIG" "$@"
}

[[ "$(id -u)" == 0 ]] || {
  echo "run as root" >&2
  exit 1
}
[[ "$PRESET" == server || "$PRESET" == core ]] || {
  echo "preset must be server or core" >&2
  exit 1
}
test -f "$FLAKE/flake.nix"

if [[ ! -x "$NIX_BIN/nix" ]]; then
  log "installing Nix (official installer)"
  curl -sSfL https://channels.nixos.org/nix-latest/nix-installer |
    sh -s -- install linux --no-confirm
else
  log "Nix already installed: $("$NIX_BIN/nix" --version)"
fi

log "activating homeConfigurations.$CONFIG for $USER_NAME"
out="$(mktemp -d)"
chown "$USER_NAME" "$out"
as_user "$NIX_BIN/nix" build --print-build-logs \
  "$FLAKE#homeConfigurations.$CONFIG.activationPackage" -o "$out/hm"
# A file home-manager wants to write that already exists is moved aside.
as_user env HOME_MANAGER_BACKUP_EXT=pre-nix "$out/hm/activate"
rm -rf "$out"

log "linking the config files (stow)"
# A plain file where a link belongs (a fresh box's stock ~/.bashrc, say) makes
# stow refuse the whole tree: move such files aside, keeping them.
ts="$(date +%Y%m%d%H%M%S)"
{ as_user stow -n --restow . 2>&1 || true; } |
  sed -n -e 's/.*existing target is neither a link nor a directory: //p' \
    -e 's/.*over existing target \(.*\) since neither a link nor a directory.*/\1/p' |
  while IFS= read -r conflict; do
    if [[ -f "$HOME_DIR/$conflict" && ! -L "$HOME_DIR/$conflict" ]]; then
      mv -v "$HOME_DIR/$conflict" "$HOME_DIR/$conflict.pre-dotfiles-$ts"
    fi
  done
as_user stow --restow .

log "removing what install_linux.sh installed per user"
for f in "$HOME_DIR/.local/bin/mise" "$HOME_DIR/.local/bin/zoxide" "$HOME_DIR/.local/bin/oh-my-posh" \
  "$HOME_DIR/.cargo/bin/git-tool"; do
  if [[ -f "$f" && ! -L "$f" ]]; then
    rm -v "$f"
  fi
done
# The global [tools] are gone from .config/mise/config.toml: drop their installs.
as_user mise prune --yes 2>&1 | tail -5 || true

log "collecting garbage"
# The build leaves the compilers for nix/pkgs (Rust, Go) in the store: about
# 2 GB nothing refers to any more.
"$NIX_BIN/nix-store" --gc 2>&1 | tail -1

log "checks"
as_user bash -lc 'for t in fish nvim git eza zoxide oh-my-posh mise stow; do printf "%-11s %s\n" "$t" "$(command -v "$t")"; done'

log "LINUX-BOOTSTRAP-DONE"
