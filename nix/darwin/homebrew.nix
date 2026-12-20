# Homebrew is left with what Nix can't do well on macOS: GUI apps (casks),
# Mac App Store apps, and formulae that aren't in nixpkgs. Profiles and hosts
# add to these lists.
{ user, ... }:
{
  nix-homebrew = {
    enable = true;
    inherit user;
    # Take over the Homebrew that is already in /opt/homebrew.
    autoMigrate = true;
    # Taps stay ordinary git clones that `brew` updates; pinning them in
    # flake.lock can come later.
    mutableTaps = true;
  };

  homebrew = {
    enable = true;
    onActivation = {
      # Phase 1: never remove anything that isn't declared yet. Switch to
      # "uninstall" once the declared lists are complete (phase 2).
      cleanup = "none";
      autoUpdate = false;
      upgrade = false;
    };
    global.autoUpdate = false;

    taps = [
      "homebrew-ffmpeg/ffmpeg"
      "spechtlabs/tap"
    ];

    brews = [
      # nixpkgs' ffmpeg-full only gets fdk-aac when built as unfree from
      # source on every nixpkgs bump; the tap builds it once per release.
      {
        name = "homebrew-ffmpeg/ffmpeg/ffmpeg";
        args = [ "with-fdk-aac" ];
      }
    ];

    masApps = {
      "Refined GitHub" = 1519867270;
      "iStatistica Pro" = 1447778660;
    };
  };
}
