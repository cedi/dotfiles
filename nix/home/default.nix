# Every machine, Mac and Linux: packages only. The config files are still
# linked by stow; home-manager takes them over in phase 2, so no programs.*
# module is enabled here yet (each would write its own config file).
{
  lib,
  pkgs,
  user,
  ...
}:
{
  imports = [ ./packages.nix ];

  home.username = user;
  home.homeDirectory = lib.mkDefault (
    if user == "root" then
      "/root"
    else if pkgs.stdenv.hostPlatform.isDarwin then
      "/Users/${user}"
    else
      "/home/${user}"
  );
  home.stateVersion = "26.11";
}
