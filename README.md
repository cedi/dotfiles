# dotfiles

My machines, described by a Nix flake: [nix-darwin](https://github.com/nix-darwin/nix-darwin) on the Macs, [home-manager](https://github.com/nix-community/home-manager) for the tools on every machine. The config files themselves are still linked with [GNU Stow](https://www.gnu.org/software/stow/) until home-manager takes them over.

![Screenshot](screenshot.png?raw=true)

[docs/nix-migration.md](docs/nix-migration.md) has the layout, where a new tool goes, day-to-day commands and the status of each machine.

## Machines

| Machine     | How it's managed                                                                 |
| ----------- | -------------------------------------------------------------------------------- |
| zia, nyx    | nix-darwin + home-manager, profiles `workstation` and `personal`                 |
| zoe (work)  | nix-darwin + home-manager, profiles `workstation` and `work`                     |
| Linux boxes | home-manager, via `nix/bootstrap-linux.sh`, run by Buckle (SpechtLabs/homelab)   |
| Windows     | [windows/README.md](windows/README.md)                                           |

## A new Mac

1. Add `nix/hosts/<name>.nix` and a `darwinConfigurations.<name>` entry in `flake.nix`. The host file turns on `dotfiles.macos.enable` and `home-manager.users.<user>.dotfiles.links.enable`, and lists its Dock in `system.defaults.dock.persistent-apps` (see `nix/hosts/zia.nix`).
2. Clone the repo to `~/.dotfiles` (macOS's own `git` works once the Xcode Command Line Tools are installed).
3. Run the bootstrap. It asks for sudo once, then installs Nix, builds and activates the Mac's system and sets fish as the login shell:

   ```bash
   sudo -v && (sudo nohup /bin/bash ~/.dotfiles/nix/bootstrap-darwin.sh <name> "$USER" \
     > ~/nix-bootstrap.log 2>&1 < /dev/null &)
   ```

4. `./setup_macos.sh` does the one-time setup that isn't a preference: Remote Login, login items, Night Shift and Raycast's settings. The config files, the macOS defaults and the Dock come from the switch.

After that, `sudo darwin-rebuild switch --flake ~/.dotfiles#<name>` applies changes.

## What's included

- **Shell**: fish as the login shell with a modular `conf.d/`, an Oh My Posh prompt, zsh config too.
- **Editor**: Neovim with LazyVim.
- **Tools**: globally installed tools come from Nix (`nix/home/packages.nix`, `nix/profiles/*/home.nix`). GUI apps are Homebrew casks declared in nix-darwin, and anything undeclared is uninstalled on the next switch.
- **Per-repo toolchains**: mise, from each repo's `.mise.toml`. mise installs nothing globally.
- **Git-Tool**: packaged in `nix/pkgs/git-tool.nix`, config in `.config/git-tool/git-tool.yml`.

## Linux

Buckle's dotfiles module (SpechtLabs/homelab) checks out a pinned commit and runs the bootstrap; by hand it's:

```bash
sudo bash ~/.dotfiles/nix/bootstrap-linux.sh "$USER" server   # or core (adds Kubernetes tools and git-tool)
```

It installs Nix, activates `homeConfigurations.<preset>-<user>-<arch>` and links the config files with stow. Afterwards `home-manager switch --flake ~/.dotfiles#<preset>-<user>-<arch>` applies changes.

## CI

`main` is what the machines pull, so changes get checked before they land there. Each layer runs locally too:

```bash
mise run ci            # static: shellcheck, fish/zsh/bash syntax, stylua, schema checks, stow dry run, gitleaks
mise run smoke         # behaviour: stow into an empty $HOME, start fish/zsh/bash/git/tmux/mise/nvim
mise tasks             # every individual check
```

- `ci.yml` runs on every PR and exposes one `CI passed` job, the check the branch ruleset requires. Besides the two layers above, it formats and evaluates the flake, builds `nix/pkgs`, the Linux home configurations (x86_64, and aarch64 for the Pis) and zia's whole nix-darwin system on macOS.
- The CI toolchain is pinned in `.mise.toml`, which is not symlinked (see `.stow-local-ignore`). `fish`, `zsh`, `stow` and `tmux` have no mise backend and come from apt or Nix.
- Known secret-scan findings live in `.gitleaksignore`.
- Renovate (`renovate.json`) keeps the pinned tools, GitHub Actions and `flake.lock` current (lock file maintenance every Monday). Digest, patch and minor updates and the lock refresh merge themselves once `CI passed` is green; majors wait for approval on the Dependency Dashboard issue.
- `mise run hooks:install` turns on the pre-commit hook in `.githooks/`, which runs gitleaks on staged changes before every commit. It refuses to commit if gitleaks can't run; `git commit --no-verify` skips it.

## Structure

```text
.dotfiles/
├── flake.nix, flake.lock   # the machines (nix-darwin, home-manager)
├── nix/                    # hosts, profiles, packages, bootstrap-{darwin,linux}.sh
├── docs/                   # nix-migration.md
├── .config/                # config files, linked by home-manager
│   ├── fish/  nvim/  mise/  oh-my-posh/  tmux/  rex/  ghostty/  …
├── setup_macos.sh          # one-time macOS setup nix-darwin doesn't do
└── windows/                # PowerShell + winget DSC
```
