# zoe: work MacBook Pro (M4 Max), managed by Kandji, behind Zscaler.
{ lib, user, ... }:
{
  # Celonis-internal formulae, taps and casks are installed on zoe but can't be
  # declared in this public repo, so Homebrew must not remove what it doesn't
  # know. zoe is built from a private flake that declares them and sets
  # "uninstall" again (docs/nix-migration.md, phase 4).
  homebrew.onActivation.cleanup = lib.mkForce "none";

  homebrew.casks = [ "grok-build-app" ];

  homebrew.masApps = {
    "1Password for Safari" = 1569813296;
    "GarageBand" = 682658836;
    "iMovie" = 408981434;
    "Keynote" = 409183694;
    "Numbers" = 409203825;
    "Pages" = 409201541;
    "keymapp" = 6472865291;
    "Screens 5" = 1663047912;
    "Remote Desktop Scanner" = 1605485521;
  };

  # Zscaler intercepts TLS, so Nix needs its root CA to reach the binary
  # caches. The bundle is created before the first switch (docs/nix-migration.md).
  nix.settings.ssl-cert-file = "/etc/nix/ca-bundle-zscaler.pem";

  # Phase 2 (docs/nix-migration.md), with zoe's own settings where they
  # differ from zia's.
  dotfiles.macos = {
    enable = true;
    controlCenter = {
      WiFi = 18;
      Bluetooth = 2;
      AirDrop = 8;
      FocusModes = 8;
      ScreenMirroring = 8;
      Display = 8;
      Sound = 18;
      NowPlaying = 8;
    };
    spotlightShortcuts = false;
  };
  system.defaults = {
    menuExtraClock.ShowSeconds = false;
    finder.FXPreferredViewStyle = "clmv";
    screencapture.location = "/Users/${user}/Pictures/Screenshots";
    CustomUserPreferences."com.apple.ActivityMonitor".ShowCategory = 100;
    dock.persistent-apps = [
      "/System/Applications/Apps.app"
      "/System/Applications/System Settings.app"
      { spacer.small = true; }
      "/Applications/Google Chrome.app"
      "/System/Applications/Music.app"
      "/Applications/1Password.app"
      { spacer.small = true; }
      "/Applications/Slack.app"
      "/Users/${user}/Applications/Chrome Apps.localized/Google Calendar.app"
      "/Users/${user}/Applications/Chrome Apps.localized/Google Meet.app"
      "/Applications/Obsidian.app"
      "/Applications/DeskPad.app"
      { spacer.small = true; }
      "/Applications/Rex.app"
      "/Applications/T3 Code (Nightly).app"
      "/Applications/Cursor.app"
      { spacer.small = true; }
    ];
  };

  home-manager.users.${user}.dotfiles.links = {
    enable = true;
    # zoe keeps files of its own (Celonis) in ~/.claude/rules,
    # ~/.config/mise and ~/.config/opencode, so only the repo's files are
    # linked there; .config/ccstatusline and .config/kush are linked whole, as
    # stow did on zoe.
    paths = [
      ".azure"
      ".bash_profile"
      ".bashrc"
      ".gitconfig"
      ".ripgreprc"
      ".ssh"
      ".tmux"
      ".tmux.conf"
      ".zshenv"
      ".zshrc"

      ".claude/rules/session-log.md"

      ".config/atuin"
      ".config/bat"
      ".config/ccstatusline"
      ".config/dotfiles"
      ".config/fish"
      ".config/ghostty"
      ".config/git/attributes"
      ".config/git/dyff-diff"
      ".config/git-tool"
      ".config/kush"
      ".config/mise/config.toml"
      ".config/nvim"
      ".config/oh-my-posh"
      ".config/opencode/agents"
      ".config/rex"
      ".config/tmux"
    ];
  };
}
