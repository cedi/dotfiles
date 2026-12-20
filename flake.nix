{
  description = "cedi's machines: nix-darwin on the Macs, home-manager everywhere";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Installs Homebrew itself. Casks and the few remaining formulae are declared
    # through nix-darwin's `homebrew` module (nix/darwin/homebrew.nix).
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
  };

  outputs =
    inputs@{ self, nixpkgs, ... }:
    let
      mk = import ./nix/lib { inherit inputs self; };
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      pkgsFor = system: nixpkgs.legacyPackages.${system}.extend self.overlays.default;
    in
    {
      # Packages that are not in nixpkgs (git-tool, sigil, mmdr, ...).
      overlays.default = import ./nix/pkgs;

      # mkDarwin / mkHome, exported so a private flake can build on top of this
      # one (the Celonis-only bits of zoe must not land in this public repo).
      lib = mk;

      darwinConfigurations = {
        zia = mk.mkDarwin {
          host = "zia";
          user = "cedi";
          profiles = [
            "workstation"
            "personal"
          ];
        };
        nyx = mk.mkDarwin {
          host = "nyx";
          user = "cedi";
          profiles = [
            "workstation"
            "personal"
          ];
        };
        zoe = mk.mkDarwin {
          host = "zoe";
          user = "c.specht";
          profiles = [
            "workstation"
            "work"
          ];
        };
      };

      # Linux boxes (phase 5): plain home-manager on Ubuntu / Raspberry Pi OS.
      homeConfigurations = {
        "server-aarch64" = mk.mkHome {
          system = "aarch64-linux";
          user = "cedi";
          profiles = [ "server" ];
        };
        "server-x86_64" = mk.mkHome {
          system = "x86_64-linux";
          user = "cedi";
          profiles = [ "server" ];
        };
      };

      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          inherit (pkgs) git-tool sigil mmdr;
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { inherit (pkgs) gnu-prefixed; }
      );

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
