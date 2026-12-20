# Skip the rest if not running interactively
[[ -o interactive ]] || return

source ~/.zshenv

[ -f "$DOTFILE_HOME/oh-my-posh.zsh" ] && source "$DOTFILE_HOME/oh-my-posh.zsh"

#[ -f "$DOTFILE_HOME/oh-my-zsh.zsh" ] && source "$DOTFILE_HOME/config/oh-my-zsh.zsh"
[ -f "$DOTFILE_HOME/zinit.zsh" ] && source "$DOTFILE_HOME/zinit.zsh"

autoload -U compinit; compinit
zinit cdreplay -q

[ -f "$DOTFILE_HOME/aliases.zsh" ] && source "$DOTFILE_HOME/aliases.zsh"
[ -f "$DOTFILE_HOME/completion.zsh" ] && source "$DOTFILE_HOME/completion.zsh"
[ -f "$DOTFILE_HOME/history.zsh" ] && source "$DOTFILE_HOME/history.zsh"
[ -f "$DOTFILE_HOME/shell-integrations.zsh" ] && source "$DOTFILE_HOME/shell-integrations.zsh"

# If you're using macOS, you'll want this enabled
[ -f "/opt/homebrew/bin/brew" ] && eval "$(/opt/homebrew/bin/brew shellenv)"

# Nix comes before Homebrew (see .config/fish/conf.d/brew.fish).
for nix_bin in /nix/var/nix/profiles/default/bin /run/current-system/sw/bin "/etc/profiles/per-user/$USER/bin"; do
  [ -d "$nix_bin" ] && PATH="$nix_bin:${PATH//$nix_bin:/}"
done
unset nix_bin

# Manual atuin installer drops env; brew/mise put atuin on PATH directly
[ -f "$HOME/.atuin/bin/env" ] && . "$HOME/.atuin/bin/env"

command -v atuin >/dev/null 2>&1 && eval "$(atuin init zsh)"

[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
