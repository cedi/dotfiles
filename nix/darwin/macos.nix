# macOS settings that setup_macos_defaults.sh and setup_dock.sh used to write.
# What those scripts did that isn't a preference is in setup_macos.sh.
# Off by default: a host turns it on with dotfiles.macos.enable (phase 2 in
# docs/nix-migration.md), and sets its own Dock apps
# (system.defaults.dock.persistent-apps).
#
# Typed options where nix-darwin has one; CustomUserPreferences for other keys
# of an ordinary domain; the activation script below for what neither can
# express. The defaults are zia's as of 2026-12-21; nyx and zoe override what
# they have differently (clock seconds, Finder view, screenshot folder, menu
# bar items, the Spotlight shortcuts).
#
# Not here, because they aren't preferences: Remote Login, Gatekeeper and
# FileVault, the computer name (networking.computerName), Touch ID for sudo
# (default.nix), login items, and restoring Raycast's settings.
{
  config,
  lib,
  user,
  ...
}:
let
  cfg = config.dotfiles.macos;

  # -currentHost (ByHost) preferences, written as the user.
  asUser = cmd: ''launchctl asuser "$(id -u -- ${user})" sudo --user=${user} -- ${cmd}'';

  # Symbolic hotkeys, added one by one: writing AppleSymbolicHotKeys as a whole
  # would drop every shortcut not listed. Parameters: character, key code,
  # modifier mask (524288 = Option, 1572864 = Option+Command); 49 is Space.
  hotkey = id: modifiers: ''
    ${asUser "defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add ${toString id} '<dict><key>enabled</key><${lib.boolToString cfg.spotlightShortcuts}/><key>value</key><dict><key>type</key><string>standard</string><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>${toString modifiers}</integer></array></dict></dict>'"}
  '';
in
{
  options.dotfiles.macos = {
    enable = lib.mkEnableOption "the macOS defaults and Dock settings";

    controlCenter = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      # zia's. 2 = hidden, 8 = shown when active, 18 = always shown,
      # 24 = hidden. nix-darwin's controlcenter options are booleans and can't
      # say "when active".
      default = {
        WiFi = 24;
        Bluetooth = 8;
        AirDrop = 8;
        FocusModes = 8;
        ScreenMirroring = 8;
        Display = 8;
        Sound = 18;
        NowPlaying = 8;
      };
      description = "Control Center items in the menu bar (-currentHost com.apple.controlcenter).";
    };

    spotlightShortcuts = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Option+Space for Spotlight and Option+Command+Space for Finder search. Off where a launcher such as Raycast takes Option+Space.";
    };
  };

  config = lib.mkIf cfg.enable {
    system.defaults = {
      NSGlobalDomain = {
        AppleInterfaceStyle = "Dark";
        AppleShowScrollBars = "Automatic";
        AppleScrollerPagingBehavior = false;
        NSTableViewDefaultSizeMode = 1;
        _HIHideMenuBar = false;
        AppleShowAllExtensions = true;
        NSDocumentSaveNewDocumentsToCloud = false;
        # Fast key repeat, and no press-and-hold accents (key repeat in vim).
        KeyRepeat = 2;
        InitialKeyRepeat = 15;
        ApplePressAndHoldEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        "com.apple.swipescrolldirection" = true;
      };

      menuExtraClock = {
        ShowDate = 1;
        ShowDayOfWeek = true;
        IsAnalog = false;
        FlashDateSeparators = false;
        ShowSeconds = lib.mkDefault true;
      };

      finder = {
        AppleShowAllFiles = true;
        ShowPathbar = true;
        ShowStatusBar = true;
        _FXShowPosixPathInTitle = true;
        _FXSortFoldersFirst = true;
        FXPreferredViewStyle = lib.mkDefault "icnv";
        FXEnableExtensionChangeWarning = false;
      };

      trackpad = {
        Clicking = true;
        TrackpadThreeFingerDrag = true;
      };
      magicmouse.MouseButtonMode = "OneButton";

      screencapture = {
        type = "png";
        disable-shadow = true;
      };

      dock = {
        orientation = "left";
        tilesize = 48;
        largesize = 48;
        magnification = false;
        mineffect = "scale";
        minimize-to-application = true;
        mru-spaces = false;
        show-recents = false;
        show-process-indicators = true;
      };

      CustomUserPreferences = {
        NSGlobalDomain = {
          NSRecentDocumentsLimit = 10;
          "com.apple.mouse.scaling" = 2.0;
          "com.apple.scrollwheel.scaling" = 0.5;
        };
        "com.apple.driver.AppleBluetoothMultitouch.mouse" = {
          MouseHorizontalScroll = true;
          MouseMomentumScroll = true;
          MouseVerticalScroll = true;
        };
        "com.apple.menuextra.battery".ShowPercent = "YES";
        "com.apple.Siri".StatusMenuVisible = false;
        "com.apple.systemuiserver"."NSStatusItem Visible com.apple.TimeMachine" = true;
        # No .DS_Store files on network and USB volumes.
        "com.apple.desktopservices" = {
          DSDontWriteNetworkStores = true;
          DSDontWriteUSBStores = true;
        };
        # Photos doesn't open when a camera or phone is connected.
        "com.apple.ImageCapture".disableHotPlug = true;
        "com.apple.ActivityMonitor".ShowCategory = lib.mkDefault 0;
        # Accessories connect without asking while the Mac is unlocked.
        "com.apple.security.authorization".allowAccessories = 2;
      };
      CustomSystemPreferences."com.apple.security.smartcard".allowSmartCard = true;
    };

    system.activationScripts.postActivation.text = ''
      echo "applying the ByHost menu bar settings and hotkeys..." >&2
      ${lib.concatStrings (
        lib.mapAttrsToList (item: value: ''
          ${asUser "defaults -currentHost write com.apple.controlcenter ${item} -int ${toString value}"}
        '') cfg.controlCenter
      )}
      ${asUser "defaults -currentHost write com.apple.Spotlight MenuItemHidden -bool true"}
      # Spotlight search: Option+Space. Finder search: Option+Command+Space.
      # Written either way, so turning them off here turns them off on the Mac.
      ${hotkey 64 524288}
      ${hotkey 65 1572864}
    '';
  };
}
