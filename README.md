# dotfiles

My machines, described by a Nix flake: [nix-darwin](https://github.com/nix-darwin/nix-darwin) on the Macs, [home-manager](https://github.com/nix-community/home-manager) for the tools on every machine. The config files themselves are still linked with [GNU Stow](https://www.gnu.org/software/stow/) until home-manager takes them over.

![Screenshot](screenshot.png?raw=true)

[docs/nix-migration.md](docs/nix-migration.md) has the layout, where a new tool goes, day-to-day commands and the status of each machine.

## Machines

| Machine     | How it's managed                                                                 |
| ----------- | -------------------------------------------------------------------------------- |
| zia, nyx    | nix-darwin + home-manager, profiles `workstation` and `personal`                 |
| zoe (work)  | nix-darwin + home-manager, profiles `workstation` and `work`                     |
| Linux boxes | `install_linux.sh` (apt + mise), driven by Buckle; moving to home-manager next   |
| Windows     | [windows/README.md](windows/README.md)                                           |

## A new Mac

1. Add `nix/hosts/<name>.nix` and a `darwinConfigurations.<name>` entry in `flake.nix`.
2. Clone the repo to `~/.dotfiles` (macOS's own `git` works once the Xcode Command Line Tools are installed).
3. Run the bootstrap. It asks for sudo once, then installs Nix, builds and activates the Mac's system and sets fish as the login shell:

   ```bash
   sudo -v && (sudo nohup /bin/bash ~/.dotfiles/nix/bootstrap-darwin.sh <name> "$USER" \
     > ~/nix-bootstrap.log 2>&1 < /dev/null &)
   ```

4. `cd ~/.dotfiles && stow .` links the config files. `./setup_macos_defaults.sh` and `./setup_dock.sh` set the macOS defaults and the Dock until those move into nix-darwin.

After that, `sudo darwin-rebuild switch --flake ~/.dotfiles#<name>` applies changes.

## What's included

- **Shell**: fish as the login shell with a modular `conf.d/`, an Oh My Posh prompt, zsh config too.
- **Editor**: Neovim with LazyVim.
- **Tools**: globally installed tools come from Nix (`nix/home/packages.nix`, `nix/profiles/*/home.nix`). GUI apps are Homebrew casks declared in nix-darwin, and anything undeclared is uninstalled on the next switch.
- **Per-repo toolchains**: mise, from each repo's `.mise.toml`. On the Macs mise installs nothing globally; on the Linux boxes `.config/mise/config.toml` still provides the global tools until they move to home-manager.
- **Git-Tool**: packaged in `nix/pkgs/git-tool.nix` (Linux: built with Cargo by `install_linux.sh`), config in `.config/git-tool/git-tool.yml`.

## Linux

```bash
cd ~/.dotfiles
./install_linux.sh --preset server   # or core, full
stow .
```

## CI

`main` is what the machines pull, so changes get checked before they land there. Each layer runs locally too:

```bash
mise run ci            # static: shellcheck, fish/zsh/bash syntax, stylua, schema checks, stow dry run, gitleaks
mise run smoke         # behaviour: stow into an empty $HOME, start fish/zsh/bash/git/tmux/mise/nvim
mise run e2e:linux     # the real install_linux.sh in a clean Ubuntu container (needs docker)
mise tasks             # every individual check
```

- `ci.yml` runs on every PR and exposes one `CI passed` job, the check the branch ruleset requires. Besides the two layers above, it formats and evaluates the flake on Linux, builds `nix/pkgs` and the Linux home configuration, and builds zia's whole nix-darwin system on macOS.
- `e2e.yml` runs the Linux installer on every PR (`server` preset) and weekly for all presets, so upstream breakage shows up without a commit.
- The CI toolchain is pinned in `.mise.toml`, which is not symlinked (see `.stow-local-ignore`). `fish`, `zsh`, `stow` and `tmux` have no mise backend and come from apt or Nix.
- Known secret-scan findings live in `.gitleaksignore`.
- Renovate (`renovate.json`) keeps the pinned tools, GitHub Actions and `flake.lock` current (lock file maintenance every Monday). Digest, patch and minor updates and the lock refresh merge themselves once `CI passed` is green; majors wait for approval on the Dependency Dashboard issue.
- `mise run hooks:install` turns on the pre-commit hook in `.githooks/`, which runs gitleaks on staged changes before every commit. It refuses to commit if gitleaks can't run; `git commit --no-verify` skips it.

## Structure

```text
.dotfiles/
├── flake.nix, flake.lock   # the machines (nix-darwin, home-manager)
├── nix/                    # hosts, profiles, packages, bootstrap-darwin.sh
├── docs/                   # nix-migration.md
├── .config/                # config files, linked by stow
│   ├── fish/  nvim/  mise/  oh-my-posh/  tmux/  rex/  ghostty/  …
├── setup_macos_defaults.sh # macOS defaults (moving into nix-darwin)
├── setup_dock.sh           # Dock layout (moving into nix-darwin)
├── install_linux.sh        # Linux bootstrap (apt + mise), until home-manager
└── windows/                # PowerShell + winget DSC
```
