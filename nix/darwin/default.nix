# Every Mac: Nix itself, Homebrew, shells, fonts and the user. macOS defaults
# and the Dock still come from setup_macos_defaults.sh and setup_dock.sh until
# phase 2.
{
  pkgs,
  host,
  user,
  ...
}:
{
  imports = [
    ./homebrew.nix
    ./macos.nix
  ];

  system.stateVersion = 6;
  system.primaryUser = user;

  networking.hostName = host;
  networking.computerName = host;

  users.users.${user}.home = "/Users/${user}";

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "@admin" ];
  };
  # Dedupe the store on a schedule (auto-optimise-store is unreliable on macOS).
  nix.optimise.automatic = true;
  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };

  # The shells read nix-darwin's /etc/{zshrc,zshenv,fish/…} for PATH. Fish
  # becomes the login shell from the Nix store in phase 1 (see docs/nix-migration.md).
  # Touch ID for sudo, as every Mac had it in /etc/pam.d/sudo_local before.
  security.pam.services.sudo_local.touchIdAuth = true;

  # FiraCode Nerd Font (terminals, editor) and Fira Code (fallback).
  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
    fira-code
  ];

  programs.zsh.enable = true;
  programs.fish.enable = true;
  environment.shells = [ pkgs.fish ];
}
