# What every Mac gets on top of nix/darwin: apps, macOS defaults and the Dock's
# settings. Most GUI apps are still casks (Zed isn't: it's in home.nix); moving
# the ones nixpkgs packages well (ghostty-bin, obsidian, raycast, slack, …) is a
# later step.
_: {
  dotfiles.macos.enable = true;

  # Homebrew refuses formulae and casks from third-party taps it doesn't
  # trust (HOMEBREW_REQUIRE_TAP_TRUST), which would abort activation.
  homebrew.taps = [
    {
      name = "homebrew-ffmpeg/ffmpeg";
      trusted = true;
    }
    {
      name = "spechtlabs/tap";
      trusted = true;
    }
  ];

  homebrew.brews = [
    "mas" # installs the masApps
    # nixpkgs' ffmpeg-full only gets fdk-aac when built as unfree from
    # source on every nixpkgs bump; the tap builds it once per release.
    {
      name = "homebrew-ffmpeg/ffmpeg/ffmpeg";
      args = [ "with-fdk-aac" ];
    }
    "spechtlabs/tap/tgt"
  ];

  homebrew.casks = [
    "1password" # browser integration needs it in /Applications
    "1password-cli" # app integration (biometric unlock) expects /usr/local/bin/op
    "orbstack" # privileged helper
    "ghostty"
    "raycast"
    "jordanbaird-ice"
    "obsidian"
    "signal"
    "telegram"
    "slack"
    "bruno"
    "inkscape"
    "yubico-authenticator" # no macOS build in nixpkgs
    "raspberry-pi-imager" # no macOS build in nixpkgs
    "spechtlabs/tap/kush"
    "spechtlabs/tap/needle"
  ];

  # Not rex-app: Rex updates itself, and handing an installed Rex.app to
  # Homebrew (--force) quits Rex and every session it hosts. Declare it once
  # the installed version matches the cask, so `brew install --adopt` can take
  # it over in place.

  # App Store apps, by ID. With cleanup = "uninstall", an undeclared one is
  # removed on the next switch.
  homebrew.masApps = {
    "1Password for Safari" = 1569813296;
    "iStatistica Pro" = 1447778660;
    "Refined GitHub" = 1519867270;
  };
}
