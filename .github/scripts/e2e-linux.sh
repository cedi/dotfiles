#!/usr/bin/env bash
# End-to-end test of install_linux.sh on a clean Ubuntu.
#
#   .github/scripts/e2e-linux.sh [preset]      (default: server)
#
# Runs the installer from the current checkout, as a normal user with sudo, in
# a throwaway container, then checks that the tools exist and that a fresh shell
# starts cleanly. Needs docker. Only tracked and not-gitignored files go into the
# container, so local secrets (ssh keys, token caches) never get copied in.

set -euo pipefail

preset="${1:-server}"
image="${E2E_IMAGE:-ubuntu:24.04}"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# --- inside the container ----------------------------------------------------
if [[ "${E2E_INNER:-}" == "1" ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq sudo curl git ca-certificates >/dev/null

  useradd -m -s /bin/bash dev
  echo 'dev ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/dev
  mkdir -p /home/dev/.dotfiles
  tar -xzf /tmp/dotfiles.tgz -C /home/dev/.dotfiles
  chown -R dev:dev /home/dev

  # DOTFILES_NO_UPDATE pins the checkout: the installer must not pull `main` over it.
  su dev -c "cd ~ && DOTFILES_NO_UPDATE=1 ~/.dotfiles/install_linux.sh --yes --preset $preset"

  echo
  echo "=== verifying the result ==="
  su dev -c "PRESET=$preset bash -s" <<'VERIFY'
set -uo pipefail
# mise shims: neovim comes from the global mise config, not apt
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/.local/share/mise/shims:$PATH"
failures=0
ok()   { printf '  ok    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; failures=$((failures + 1)); }

tools="fish tmux stow fzf rg tree git nvim eza oh-my-posh zoxide mise"
for t in $tools; do
  if command -v "$t" >/dev/null; then ok "$t installed"; else bad "$t missing"; fi
done

for p in .config/fish .config/nvim .config/oh-my-posh .gitconfig .tmux.conf; do
  if [[ -e "$HOME/$p" ]]; then ok "$p linked"; else bad "$p not linked"; fi
done

# A fresh shell on the freshly installed machine must start without errors.
out="$(env -i HOME="$HOME" PATH="$PATH" TERM=xterm-256color fish -i -c true 2>&1 | grep -v -E '^\s*mise ' || true)"
if [[ -z "$out" ]]; then ok "fish starts cleanly"; else bad "fish start output:"; printf '%s\n' "$out" | head -10 | sed 's/^/          /'; fi

# Running the installer a second time must work (it advertises idempotence).
if DOTFILES_NO_UPDATE=1 "$HOME/.dotfiles/install_linux.sh" --yes --preset "$PRESET" >/tmp/second-run.log 2>&1; then
  ok "installer is idempotent (second run succeeded)"
else
  bad "second installer run failed"; tail -15 /tmp/second-run.log | sed 's/^/          /'
fi

# Same behavioural checks as CI's smoke test (zsh is not part of this preset).
if "$HOME/.dotfiles/.github/scripts/smoke.sh" links fish bash git tmux nvim; then ok "smoke checks"; else bad "smoke checks"; fi

[[ $failures -eq 0 ]] || { echo "e2e: $failures check(s) failed" >&2; exit 1; }
echo "e2e: all checks passed"
VERIFY
  exit 0
fi

# --- on the host -------------------------------------------------------------
command -v docker >/dev/null || { echo "docker is required" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# COPYFILE_DISABLE: macOS tar would add ._* AppleDouble files that nvim then tries to load as Lua
(cd "$repo" && git ls-files -z --cached --others --exclude-standard | COPYFILE_DISABLE=1 tar --null -T - -czf "$tmp/dotfiles.tgz")

# Pass GITHUB_TOKEN through when the caller has one (CI does): mise, gh and
# friends use it to stay under GitHub's unauthenticated API rate limit.
docker run --rm \
  -e E2E_INNER=1 \
  ${GITHUB_TOKEN:+-e GITHUB_TOKEN} \
  -v "$tmp/dotfiles.tgz:/tmp/dotfiles.tgz:ro" \
  -v "$repo/.github/scripts/e2e-linux.sh:/e2e.sh:ro" \
  "$image" bash /e2e.sh "$preset"
