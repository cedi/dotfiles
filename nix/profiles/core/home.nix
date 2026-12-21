# Linux boxes I work from (the jumphost): what install_linux.sh's `core`
# preset added on top of `server`.
{ pkgs, ... }:
{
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
