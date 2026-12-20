# The tools every machine gets, servers included. Roughly install_linux.sh's
# `server` preset plus .Brewfile.core's shell and CLI basics.
#
# Globally installed tools live here and in the profiles. Toolchains a single
# repo needs belong in that repo's .mise.toml, not here.
{ lib, pkgs, ... }:
{
  home.packages =
    with pkgs;
    [
      # Shell & terminal
      fish
      tmux
      stow # links the config files until home-manager takes them over (phase 2)
      zoxide
      fzf
      oh-my-posh
      atuin

      # CLI basics
      eza
      bat
      ripgrep
      tree
      htop
      btop
      watch
      jq
      yq-go
      curl
      wget
      unzip

      # Version control
      git
      git-lfs
      gh
      delta
      gnupg

      # Editor
      neovim
      tree-sitter

      # Per-repo toolchains (.mise.toml); mise no longer installs global tools.
      mise
    ]
    # nvim-treesitter compiles its parsers; macOS has clang from the CLT.
    ++ lib.optionals stdenv.hostPlatform.isLinux [ gcc ];
}
