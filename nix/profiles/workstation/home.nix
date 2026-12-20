# Machines I work at (the Macs). Replaces the rest of .Brewfile.core and
# .Brewfile.extras, and the [tools] of the global mise config.
{ lib, pkgs, ... }:
{
  home.packages =
    with pkgs;
    [
      # Editor support
      lua-language-server

      # Runtimes needed outside any repo (npx-launched tools, scripts). A repo's
      # .mise.toml still picks its own versions inside that repo.
      nodejs # LTS, always in the binary cache; repos pin their own node in .mise.toml
      python315
      go
      rustup
      bun
      uv

      # CLI productivity
      difftastic
      dust
      glow
      gron
      hyperfine
      just
      lazygit
      sd
      tokei
      yazi
      dyff
      tuicr
      fastfetch
      tldr
      cloc
      procs
      mods
      termshot
      navi

      # Build tools
      autoconf
      automake
      cmake
      gnumake
      pkgconf

      # Networking
      mtr
      nmap
      ipcalc
      mosh
      xh
      lftp

      # Media & imaging (ffmpeg with fdk-aac comes from Homebrew on the Macs)
      imagemagick
      exiftool
      libwebp
      libjxl
      libheif
      unar
      asciinema

      # Kubernetes & GitOps
      kubectl
      kubectx
      kubernetes-helm
      helm-ls
      k9s
      stern
      kind
      kubeseal
      argocd
      fluxcd

      # Containers & supply chain
      crane
      dive
      cosign

      # Cloud & IaC
      opentofu
      terraform-ls
      hcloud
      awscli2
      azure-cli

      # Secrets
      age
      sops

      # Not in nixpkgs (nix/pkgs)
      git-tool
      sigil
      mmdr
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      # GNU tools under their g-prefixed names, as Homebrew installs them; the
      # macOS BSD tools keep their plain names (conf.d/gnutils_on_mac.fish).
      gnu-prefixed
      gnutls
      iproute2mac
      dockutil # setup_dock.sh, until the Dock moves to nix-darwin (phase 2)
      nightlight
    ];
}
