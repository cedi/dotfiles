# server, plus what I need on a Linux box I work from. Homelab's preset for it
# is called `core` (flake.nix).
{ pkgs, ... }:
{
  imports = [ ../server/home.nix ];

  home.packages = with pkgs; [
    kubectl
    kubectx
    kubernetes-helm
    k9s
    krew
    git-tool
    python3
    gnumake
    pkg-config
  ];
}
