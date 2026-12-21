# /etc/fish/config.fish runs after conf.d/ and sources `brew shellenv`, which
# puts Homebrew back in front of Nix. This file runs after it: Nix first again.
fish_add_path --global --move --path /etc/profiles/per-user/$USER/bin /run/current-system/sw/bin /nix/var/nix/profiles/default/bin

if status is-interactive
end
