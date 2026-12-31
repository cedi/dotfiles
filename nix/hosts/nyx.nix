# nyx: Mac Studio (M1 Max), private.
{ pkgs, user, ... }:
{
  # A system package, so nix-darwin copies the app to /Applications/Nix Apps.
  environment.systemPackages = [ pkgs.tailremote ];

  homebrew.casks = [ "synology-drive" ];

  homebrew.masApps = {
    "1Password for Safari" = 1569813296;
    "Transporter" = 1450874784;
  };

  # Phase 2 (docs/nix-migration.md), with nyx's own settings where they
  # differ from zia's.
  dotfiles.macos = {
    enable = true;
    controlCenter = {
      WiFi = 18;
      Bluetooth = 2;
      AirDrop = 2;
      FocusModes = 8;
      ScreenMirroring = 8;
      Display = 8;
      Sound = 18;
      NowPlaying = 8;
    };
  };
  system.defaults = {
    menuExtraClock.ShowSeconds = false;
    finder.FXPreferredViewStyle = "clmv";
    screencapture.location = "/Users/${user}/Pictures/Screenshots";
    dock.persistent-apps = [
      "/System/Applications/Apps.app"
      "/System/Applications/System Settings.app"
      { spacer.small = true; }
      "/Applications/iStatistica Pro.app"
      "/Applications/Helium.app"
      "/System/Applications/Music.app"
      "/Applications/1Password.app"
      { spacer.small = true; }
      "/Applications/Telegram.app"
      "/System/Applications/Calendar.app"
      "/Applications/Obsidian.app"
      { spacer.small = true; }
      "/Applications/Ghostty.app"
      { spacer.small = true; }
    ];
  };

  home-manager.users.${user}.dotfiles.links = {
    enable = true;
    # stow linked .config/git and .config/kush whole on nyx (zia links their
    # files), and ~/.claude/settings.json too.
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

      ".claude/rules"
      ".claude/settings.json"

      ".config/atuin"
      ".config/bat"
      ".config/ccstatusline/settings.json"
      ".config/zsh.d"
      ".config/fish"
      ".config/ghostty"
      ".config/git"
      ".config/git-tool"
      ".config/kush"
      ".config/mise"
      ".config/nvim"
      ".config/oh-my-posh"
      ".config/opencode"
      ".config/rex"
      ".config/tmux"
    ];
  };
}
