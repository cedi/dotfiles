# Every machine, Mac and Linux. The config files are linked by stow, or by
# links.nix on a host that has moved off stow (phase 2). No programs.* module
# is enabled: each would write its own copy of a config file the repo has.
{
  lib,
  pkgs,
  user,
  ...
}:
{
  imports = [
    ./packages.nix
    ./links.nix
  ];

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
