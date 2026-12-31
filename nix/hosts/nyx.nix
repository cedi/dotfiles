# nyx: Mac Studio (M1 Max), private: my remote dev workstation, usually without
# a display. Set up like zia, except for the Dock.
{ pkgs, ... }:
{
  # A system package, so nix-darwin copies the app to /Applications/Nix Apps.
  environment.systemPackages = [ pkgs.tailremote ];

  system.defaults.dock.persistent-apps = [
    "/System/Applications/Apps.app"
    "/System/Applications/System Settings.app"
    "/Applications/iStatistica Pro.app"
    { spacer.small = true; }
    "/Applications/Helium.app"
    "/Applications/needle.app"
    "/Applications/1Password.app"
    "/Applications/Obsidian.app"
    { spacer.small = true; }
    "/Applications/Rex.app"
    { spacer.small = true; }
  ];
}
