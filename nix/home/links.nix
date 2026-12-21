# The config files, linked into $HOME by home-manager instead of stow. Each
# link points at the checkout in ~/.dotfiles, not at a copy in the Nix store
# (mkOutOfStoreSymlink), so editing a file in the repo is live, as with stow.
#
# Off by default: a host turns it on once stow has been taken off it
# (docs/nix-migration.md, phase 2). Until every machine has moved, stow and this
# list link the same paths.
{ config, lib, ... }:
let
  cfg = config.dotfiles.links;
  repo = "${config.home.homeDirectory}/.dotfiles";

  # zia's list, the default. A directory is linked whole, so files a tool writes
  # there land in the (gitignored) repo directory, as they did with stow. Where
  # a tool keeps its own state next to its config (git, kush, ccstatusline),
  # only the config file is linked.
  defaultPaths = [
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

    ".config/atuin"
    ".config/bat"
    ".config/ccstatusline/settings.json"
    ".config/dotfiles"
    ".config/fish"
    ".config/ghostty"
    ".config/git/attributes"
    ".config/git/dyff-diff"
    ".config/git-tool"
    ".config/kush/config.yaml"
    ".config/mise"
    ".config/nvim"
    ".config/oh-my-posh"
    ".config/opencode"
    ".config/rex"
    ".config/tmux"
  ];
in
{
  options.dotfiles.links = {
    enable = lib.mkEnableOption "linking the config files from ~/.dotfiles with home-manager instead of stow";
    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = defaultPaths;
      description = ''
        Paths in the repo, each linked to the same path under $HOME. A host
        whose $HOME keeps files of its own in one of these directories links
        the files in it instead of the directory. Never list a path below one
        that is itself linked: the link would be written into the repo.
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
  };
}
