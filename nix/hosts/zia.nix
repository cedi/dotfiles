# zia: private Mac, Apple Silicon.
{ pkgs, user, ... }:
{
  # Phase 2 (docs/nix-migration.md): home-manager links the config files
  # instead of stow, and nix-darwin writes the macOS defaults and the Dock.
  dotfiles.macos.enable = true;

  system.defaults.dock.persistent-apps = [
    "/System/Applications/Apps.app"
    "/System/Applications/System Settings.app"
    { spacer.small = true; }
    "/Applications/iStatistica Pro.app"
    "/Applications/Helium.app"
    "/System/Applications/Music.app"
    "/Applications/1Password.app"
    { spacer.small = true; }
    "/Applications/Telegram.app"
    "/Applications/WhatsApp.app"
    "/Applications/Signal.app"
    "/System/Applications/Calendar.app"
    "/Applications/Obsidian.app"
    { spacer.small = true; }
    "/Applications/Rex.app"
    "/Applications/T3 Code (Alpha).app"
    { spacer.small = true; }
  ];

  homebrew.casks = [
    "codex"
    "cursor"
    "grok-build-app"
    "visual-studio-code"
  ];

  home-manager.users.${user} = {
    dotfiles.links.enable = true;
    home.packages = [ pkgs.cocoapods ];
  };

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
