# Nix first, ahead of Homebrew and of mise's shims (mise still puts a repo's
# pinned tools in front inside that repo). /etc/fish/config.fish runs after
# conf.d/ and can source `brew shellenv`; this file runs after it. The Macs
# use the per-user profile, the Linux boxes ~/.nix-profile; missing
# directories are skipped.
fish_add_path --global --move --path $HOME/.nix-profile/bin /etc/profiles/per-user/$USER/bin /run/current-system/sw/bin /nix/var/nix/profiles/default/bin

if status is-interactive
end
