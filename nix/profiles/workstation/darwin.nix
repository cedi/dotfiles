# GUI apps every Mac gets. They stay casks for now; moving the ones nixpkgs
# packages well (ghostty-bin, obsidian, raycast, slack, …) is a later step.
_: {
  homebrew.casks = [
    "1password" # browser integration needs it in /Applications
    "1password-cli" # app integration (biometric unlock) expects /usr/local/bin/op
    "orbstack" # privileged helper
    "ghostty"
    "rex-app"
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
  ];

  homebrew.brews = [ "spechtlabs/tap/tgt" ];
}
