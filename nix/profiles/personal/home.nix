# workstation, for my own Macs (zia, nyx).
{ pkgs, ... }:
{
  imports = [ ../workstation/home.nix ];

  home.packages = [ pkgs.cocoapods ];

  dotfiles.links.paths = [
    ".claude/rules"
    ".claude/settings.json"
    ".config/ccstatusline/settings.json"
    ".config/kush/config.yaml"
    ".config/mise"
    ".config/opencode"
  ];
}
