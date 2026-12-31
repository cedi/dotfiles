# Every machine, Mac and Linux: the user, and the dotfiles.links option. The
# tools are in the profiles. The config files are linked by links.nix on the
# Macs and by stow on the Linux boxes. No programs.* module is enabled: each
# would write its own copy of a config file the repo has.
{
  lib,
  pkgs,
  user,
  ...
}:
{
  imports = [ ./links.nix ];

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
