# zia: private Mac, Apple Silicon.
{ pkgs, user, ... }:
{
  homebrew.casks = [
    "codex"
    "cursor"
    "grok-build-app"
    "visual-studio-code"
  ];

  home-manager.users.${user}.home.packages = [ pkgs.cocoapods ];

  homebrew.masApps = {
    "WhatsApp" = 310633997;
  };
}
