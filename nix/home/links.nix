# The config files, linked into $HOME by home-manager instead of stow. Each
# link points at the checkout in ~/.dotfiles, not at a copy in the Nix store
# (mkOutOfStoreSymlink), so editing a file in the repo is live, as with stow.
#
# The workstation profile turns it on; the Linux boxes still use stow. The
# profiles and hosts each add paths, and the lists are merged.
{ config, lib, ... }:
let
  cfg = config.dotfiles.links;
  repo = "${config.home.homeDirectory}/.dotfiles";
  parentDirs = lib.unique (lib.filter (dir: dir != ".") (map dirOf cfg.paths));
in
{
  options.dotfiles.links = {
    enable = lib.mkEnableOption "linking the config files from ~/.dotfiles with home-manager instead of stow";
    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Paths in the repo, each linked to the same path under $HOME. A
        directory is linked whole, so files a tool writes there land in the
        (gitignored) repo directory. Where $HOME keeps files of its own in a
        directory, list the repo's files in it instead. Never list a path below
        one that is itself linked: the link would be written into the repo.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # A path deleted from the repo fails the build instead of leaving a
    # dangling link behind, as stow did.
    assertions =
      map (path: {
        assertion = builtins.pathExists (../.. + "/${path}");
        message = "dotfiles.links: ${path} is not in the repo; remove it from dotfiles.links.paths";
      }) cfg.paths
      ++ map (path: {
        # Below a linked directory, the link would land inside the repo.
        assertion = !lib.any (parent: lib.hasPrefix "${parent}/" path) cfg.paths;
        message = "dotfiles.links: ${path} is inside another linked path";
      }) cfg.paths;

    home.file = lib.genAttrs cfg.paths (path: {
      source = config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
    });

    # When a directory that was linked whole becomes links to the files in it,
    # home-manager keeps the old directory link and writes through it, replacing
    # the files in the repo with links to themselves. Remove such a link first.
    home.activation.unlinkLinkedParents =
      lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ]
        (
          lib.concatMapStrings (dir: ''
            if [[ "$(readlink "$HOME/"${lib.escapeShellArg dir})" == ${builtins.storeDir}/*-home-manager-files/* ]]; then
              run rm $VERBOSE_ARG "$HOME/"${lib.escapeShellArg dir}
            fi
          '') parentDirs
        );
  };
}
