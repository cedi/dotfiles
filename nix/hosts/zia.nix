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

  # Every App Store app on zia: with cleanup = "uninstall", an undeclared one
  # is removed on the next switch.
  homebrew.masApps = {
    "WhatsApp" = 310633997;
    "Xcode" = 497799835;
    "GarageBand" = 682658836;
    "iMovie" = 408981434;
    "Keynote" = 361285480;
    "Numbers" = 361304891;
    "Pages" = 361309726;
  };
}
