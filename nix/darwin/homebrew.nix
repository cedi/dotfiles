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
    # Its integrations run `brew shellenv` from /etc/{zshrc,bashrc} and
    # /etc/fish/config.fish, which puts Homebrew ahead of Nix. .zshrc, .bashrc
    # and conf.d/brew.fish set Homebrew up themselves, with Nix first.
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableZshIntegration = false;
  };

  homebrew = {
    enable = true;
    onActivation = {
      # Formulae, casks and taps that aren't declared here (or in a profile or
      # host) are uninstalled on every switch, so nothing drifts. Not "zap":
      # that would also trash the apps' settings.
      cleanup = "uninstall";
      autoUpdate = false;
      upgrade = false;
    };
    global.autoUpdate = false;

    # Homebrew refuses formulae and casks from third-party taps it doesn't
    # trust (HOMEBREW_REQUIRE_TAP_TRUST), which would abort activation.
    taps = [
      {
        name = "homebrew-ffmpeg/ffmpeg";
        trusted = true;
      }
      {
        name = "spechtlabs/tap";
        trusted = true;
      }
    ];

    brews = [
      "mas" # installs the masApps below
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
