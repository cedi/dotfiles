# Skip the rest if not running interactively
[[ -o interactive ]] || return

source ~/.zshenv

[ -f "$ZSH_D/oh-my-posh.zsh" ] && source "$ZSH_D/oh-my-posh.zsh"

#[ -f "$ZSH_D/oh-my-zsh.zsh" ] && source "$ZSH_D/config/oh-my-zsh.zsh"
[ -f "$ZSH_D/zinit.zsh" ] && source "$ZSH_D/zinit.zsh"

autoload -U compinit; compinit
zinit cdreplay -q

[ -f "$ZSH_D/aliases.zsh" ] && source "$ZSH_D/aliases.zsh"
[ -f "$ZSH_D/completion.zsh" ] && source "$ZSH_D/completion.zsh"
[ -f "$ZSH_D/history.zsh" ] && source "$ZSH_D/history.zsh"
[ -f "$ZSH_D/shell-integrations.zsh" ] && source "$ZSH_D/shell-integrations.zsh"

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
