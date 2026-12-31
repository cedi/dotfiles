# workstation, for my own Macs (zia, nyx).
_: {
  imports = [ ../workstation/darwin.nix ];

  homebrew.casks = [
    "codex"
    "grok-build-app"
    "synology-drive"
    "tailscale-app" # network extension; nixpkgs only has the CLI and daemon
    "visual-studio-code"
    "spechtlabs/tap/unifi-cli"
    "spechtlabs/tap/jacket"
  ];

  homebrew.masApps = {
    "Keynote" = 361285480;
    "Numbers" = 361304891;
    "Pages" = 361309726;
    "Transporter" = 1450874784;
    "WhatsApp" = 310633997;
    "Xcode" = 497799835;
  };
}
