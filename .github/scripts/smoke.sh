#!/usr/bin/env bash
# Fresh-machine smoke test.
#
# Stows this repo into an empty $HOME with the real `stow`, then starts every
# tool the way a new shell would and fails on any error output. Nothing touches
# the real home directory. Needs: stow, fish, zsh, bash, git, tmux.
#
#   .github/scripts/smoke.sh [component...]
#
# Components: links fish zsh bash git tmux mise nvim (default: all). zsh needs
# network on first start (zinit clones its plugins), so it can be skipped
# with SMOKE_SKIP_ZSH=1.

set -uo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fakehome="$(mktemp -d)"
# chmod first: Go's module cache is read-only and plain rm -rf trips over it.
trap 'tmux -L smoke kill-server 2>/dev/null; chmod -R u+w "$fakehome" 2>/dev/null; rm -rf "$fakehome"' EXIT

failures=0
pass() { printf '  ok    %s\n' "$1"; }
fail() {
  printf '  FAIL  %s\n' "$1"
  [[ -n "${2:-}" ]] && printf '%s\n' "$2" | head -40 | sed 's/^/          /'
  failures=$((failures + 1))
}

# Run a command in the fake home with a clean environment. PATH keeps the
# system directories plus whatever provides the tools under test.
# Runs from $fakehome like a new shell would; inheriting the repo as cwd would make
# mise in the fake home trip over the (untrusted) repo-local .mise.toml.
in_home() {
  (cd "$fakehome" && env -i HOME="$fakehome" TERM=xterm-256color LANG=C.UTF-8 \
    PATH="$tooldirs:/usr/local/bin:/usr/bin:/bin" "$@")
}

# `timeout` is GNU coreutils; stock macOS has neither it nor gtimeout unless installed.
in_home_t() {
  local secs=$1; shift
  local t=""
  if command -v timeout >/dev/null; then t="timeout"; elif command -v gtimeout >/dev/null; then t="gtimeout"; fi
  (cd "$fakehome" && ${t:+$t "$secs"} env -i HOME="$fakehome" TERM=xterm-256color LANG=C.UTF-8 \
    PATH="$tooldirs:/usr/local/bin:/usr/bin:/bin" "$@")
}

tooldirs=""
for t in stow fish zsh git tmux mise nvim fzf oh-my-posh; do
  p="$(command -v "$t" 2>/dev/null || true)"
  [[ -n "$p" ]] && tooldirs="${tooldirs:+$tooldirs:}$(dirname "$p")"
done

# --- stow ---------------------------------------------------------------
stow_out="$(stow -d "$repo" -t "$fakehome" . 2>&1)" || {
  fail "stow into empty \$HOME" "$stow_out"
  exit 1
}
# git stores symlinked submodule dirs fine, but the plugin dirs must be populated.
echo "stowed $repo -> $fakehome"

check_links() {
  echo "links"
  local broken
  broken="$(find "$fakehome" -maxdepth 5 -type l ! -exec test -e {} \; -print 2>/dev/null)"
  if [[ -z "$broken" ]]; then pass "no dangling symlinks"; else fail "dangling symlinks" "$broken"; fi
}

check_fish() {
  echo "fish"
  command -v fish >/dev/null || { fail "fish not installed"; return; }
  local out rc
  out="$(in_home_t 120 fish -i -c true 2>&1)"; rc=$?
  # zoxide is a mise shim, so a brand-new machine downloads it on the first start.
  # That progress output is expected; anything else on a first start is a bug.
  out="$(grep -v -E '^\s*mise ' <<<"$out" || true)"
  if [[ $rc -eq 0 && -z "$out" ]]; then pass "interactive start is silent"; else fail "interactive start (rc=$rc)" "$out"; fi
  out="$(in_home fish -i -c 'set -q DOTFILE_HOME; and functions -q fisher; and echo loaded' 2>&1)"
  if [[ "$out" == "loaded" ]]; then pass "config and functions/ are picked up"; else fail "fish did not load the stowed config" "$out"; fi
}

check_zsh() {
  echo "zsh"
  if [[ -n "${SMOKE_SKIP_ZSH:-}" ]]; then echo "  skip  SMOKE_SKIP_ZSH set"; return; fi
  command -v zsh >/dev/null || { fail "zsh not installed"; return; }
  local out rc
  out="$(in_home_t 240 zsh -i -c true 2>&1)"; rc=$?
  # zinit prints clone progress on the first start; only real errors count.
  local errors
  errors="$(printf '%s\n' "$out" | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -i -E 'no such file|command not found|parse error|error:|unknown option|bad pattern' || true)"
  if [[ $rc -eq 0 && -z "$errors" ]]; then
    pass "interactive start (zinit bootstrap)"
  else
    # Show what the error lines alone can't: the raw output minus zinit's download progress,
    # and which fpath directories compinit considers insecure (a common reason compdef is missing).
    local raw audit
    raw="$(printf '%s\n' "$out" | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -v -E 'Cloning|OBJ:|Downloading|Compiling|Installed|#####|^[[:space:]]*$' | tail -12)"
    audit="$(in_home zsh -f -c 'autoload -U compaudit; compaudit' 2>&1 | head -5)"
    fail "interactive start (rc=$rc)" "$errors"$'\n'"--- raw output (tail):"$'\n'"$raw"$'\n'"--- compaudit (insecure fpath dirs):"$'\n'"${audit:-none}"
  fi
}

check_bash() {
  echo "bash"
  local out rc
  # `true`, not `exit`: exit reuses the last status, and .bashrc ends in `[ -f ... ] && ...`.
  out="$(in_home bash -lc true 2>&1)"; rc=$?
  if [[ $rc -eq 0 && -z "$out" ]]; then pass "login shell is silent"; else fail "login shell (rc=$rc)" "$out"; fi
}

check_git() {
  echo "git"
  local out
  out="$(in_home git config --list --show-origin 2>&1 >/dev/null)"
  if [[ -z "$out" ]]; then pass "config and includes parse"; else fail "git config" "$out"; fi
  # Unconditional includes must exist. includeIf targets (machine-specific files
  # such as ~/src/gh/celonis/.gitconfig) are optional: git skips them when absent.
  local missing=""
  while read -r _ path; do
    path="${path/#\~/$fakehome}"
    [[ -e "$path" ]] || missing+="$path"$'\n'
  done < <(in_home git config --get-regexp '^include\.path$')
  if [[ -z "$missing" ]]; then pass "all include paths exist"; else fail "include path missing" "$missing"; fi
}

check_tmux() {
  echo "tmux"
  command -v tmux >/dev/null || { fail "tmux not installed"; return; }
  local out
  # tpm reads TMUX_PLUGIN_MANAGER_PATH before it sets it; newer tmux logs that as 'unknown variable'. Benign.
  in_home tmux -L smoke -f "$fakehome/.tmux.conf" new-session -d -s smoke "sleep 30" >/dev/null 2>&1
  out="$(in_home tmux -L smoke show-messages 2>&1 | grep -i -E 'unknown|invalid|error|not found|no such' | grep -v TMUX_PLUGIN_MANAGER_PATH || true)"
  if in_home tmux -L smoke has-session -t smoke 2>/dev/null; then pass "server starts with .tmux.conf"; else fail "tmux server did not start"; fi
  if [[ -z "$out" ]]; then pass "config sourced without errors"; else fail "tmux config errors" "$out"; fi
}

check_mise() {
  echo "mise"
  command -v mise >/dev/null || { fail "mise not installed"; return; }
  local out rc
  out="$(in_home mise install --dry-run 2>&1)"; rc=$?
  if [[ $rc -eq 0 ]]; then pass "global config resolves (tools exist, versions valid)"; else fail "mise install --dry-run (rc=$rc)" "$out"; fi
}

check_nvim() {
  echo "nvim"
  command -v nvim >/dev/null || { fail "nvim not installed"; return; }
  local out rc errors ver
  # LazyVim and nvim-treesitter here need a current Neovim. An old one (Ubuntu 24.04's
  # apt package is 0.9.5) makes `Lazy! sync` hang instead of failing, so check first.
  local min=0.11
  ver="$(in_home nvim --version | sed -n '1s/^NVIM v\([0-9]*\.[0-9]*\).*/\1/p')"
  if [[ -z "$ver" || "$(printf '%s\n%s\n' "$min" "$ver" | sort -V | head -1)" != "$min" ]]; then
    fail "nvim ${ver:-?} is too old for this config (needs >= $min)"
    return
  fi
  # First start on a new machine: bootstrap lazy.nvim, then install every plugin.
  # Mason tool downloads are cut off on exit, which is fine; they are not under test.
  out="$(in_home_t 400 nvim --headless "+Lazy! sync" +qa 2>&1)"; rc=$?
  # Mason prints "Error in command line:" when nvim exits while it is still downloading tools.
  errors="$(printf '%s\n' "$out" | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -v '^Error in command line:' | grep -A8 -E '^(Error|E[0-9]{3,4}:)|Error detected while processing|Failed to run' | head -24 || true)"
  # rc 124 = timed out: no matching error line exists, so show how far it got.
  [[ $rc -ne 0 && -z "$errors" ]] && errors="$(printf '%s\n' "$out" | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -v '^\s*$' | tail -8)"
  if [[ $rc -eq 0 && -z "$errors" ]]; then pass "plugin bootstrap and sync"; else fail "lazy sync (rc=$rc)" "$errors"; fi
  # Second start with everything installed. Headless nvim prints init errors to
  # stderr and everything else to :messages, so look at both.
  out="$(in_home_t 120 nvim --headless -c 'lua vim.wait(4000)' \
    -c "redir! > $fakehome/nvim-messages.txt | silent messages | redir END" -c 'qa!' 2>&1)"
  errors="$(printf '%s\n' "$out"; cat "$fakehome/nvim-messages.txt" 2>/dev/null)"
  errors="$(grep -A8 -E '^(Error|E[0-9]{3,4}:)|Error detected while processing|Failed to run|module .* not found' <<<"$errors" | head -24 || true)"
  if [[ -z "$errors" ]]; then pass "startup is clean with plugins installed"; else fail "nvim startup messages" "$errors"; fi
}

components=("$@")
[[ ${#components[@]} -eq 0 ]] && components=(links fish zsh bash git tmux mise nvim)
for c in "${components[@]}"; do "check_$c"; done

echo
if [[ $failures -eq 0 ]]; then echo "smoke: all checks passed"; else echo "smoke: $failures check(s) failed" >&2; exit 1; fi
