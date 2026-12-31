# Builders for the machines. A machine is a host name, a user and a list of
# profiles; each profile is a directory in nix/profiles/ with an optional
# darwin.nix (system level, Macs only) and home.nix (home-manager, everywhere).
# A profile imports the one it builds on, so a machine names only the last one:
#
#   core ─┬─ workstation ── personal
#         └─ server ─────── jumphost
{ inputs, self }:
let
  inherit (inputs)
    nixpkgs
    nix-darwin
    home-manager
    nix-homebrew
    ;
  lib = nixpkgs.lib;

  profileModules =
    kind: profiles:
    lib.concatMap (
      p:
      # Ignoring an unknown profile would uninstall everything it declares.
      lib.throwIfNot (builtins.pathExists ../profiles/${p}) "no profile ${p} in nix/profiles" (
        lib.filter builtins.pathExists [ ../profiles/${p}/${kind}.nix ]
      )
    ) profiles;

  nixpkgsSettings = {
    nixpkgs.overlays = [ self.overlays.default ];
    nixpkgs.config.allowUnfree = true;
  };
in
{
  mkDarwin =
    {
      host,
      user,
      profiles,
      system ? "aarch64-darwin",
      extraModules ? [ ],
      extraHomeModules ? [ ],
    }:
    nix-darwin.lib.darwinSystem {
      specialArgs = {
        inherit
          inputs
          self
          host
          user
          profiles
          ;
      };
      modules = [
        nixpkgsSettings
        { nixpkgs.hostPlatform = system; }
        nix-homebrew.darwinModules.nix-homebrew
        home-manager.darwinModules.home-manager
        ../darwin
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            # A file home-manager wants to write that already exists is moved
            # aside instead of failing the switch.
            backupFileExtension = "pre-nix";
            extraSpecialArgs = {
              inherit
                inputs
                self
                host
                user
                profiles
                ;
            };
            users.${user}.imports = [ ../home ] ++ profileModules "home" profiles ++ extraHomeModules;
          };
        }
      ]
      # A flake that builds on this one brings its host in extraModules.
      ++ lib.filter builtins.pathExists [ ../hosts/${host}.nix ]
      ++ profileModules "darwin" profiles
      ++ extraModules;
    };

  mkHome =
    {
      system,
      user,
      profiles,
      host ? null,
      extraModules ? [ ],
    }:
    home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        inherit system;
        inherit (nixpkgsSettings.nixpkgs) overlays config;
      };
      extraSpecialArgs = {
        inherit
          inputs
          self
          host
          user
          profiles
          ;
      };
      modules = [
        ../home
        {
          # Not NixOS: let home-manager set up XDG and nix paths itself.
          targets.genericLinux.enable = true;
          programs.home-manager.enable = true;
          # No nix-darwin here to collect garbage: a weekly user timer does.
          # Old generations go after 30 days, and with them the toolchains
          # that built nix/pkgs. Some Pis have under 10 GB free.
          nix.gc = {
            automatic = true;
            dates = [ "weekly" ];
            options = "--delete-older-than 30d";
          };
        }
      ]
      ++ profileModules "home" profiles
      ++ extraModules;
    };
}
