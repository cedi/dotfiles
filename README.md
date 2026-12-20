# dotfiles

My personal dotfiles, managed with [GNU Stow](https://www.gnu.org/software/stow/).

![Screenshot](screenshot.png?raw=true)

## Moving to Nix

The dotfiles are moving to a Nix flake: nix-darwin on the Macs, home-manager everywhere. One machine moves at a time, and until the last one has, everything below keeps working. [docs/nix-migration.md](docs/nix-migration.md) has the plan, the layout and the per-machine runbook.

## Quick Start (macOS)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/cedi/dotfiles/main/install_macos.sh)
```

This handles everything: Xcode CLI tools, Homebrew, git, cloning the repo, and runs the interactive installer.

Already have the repo cloned?

```bash
cd ~/.dotfiles
./install_macos.sh
```

## What's Included

### Brewfiles

Split into components for flexibility:

| File               | Contents                                  |
| ------------------ | ----------------------------------------- |
| `.Brewfile.core`   | Shell, editor, git, k8s tools, cloud CLIs |
| `.Brewfile.extras` | Media tools, networking, build tools      |
| `.Brewfile`        | All of the above                          |

### Shell

- **Fish** as primary shell with modular `conf.d/` config
- **Oh My Posh** prompt with custom theme
- **zsh** config also included

### Editor

- **Neovim** with LazyVim

### Tools managed by mise

Language runtimes are handled by [mise](https://mise.jdx.dev/) instead of Homebrew for easier version management:

- Node.js
- Python
- Go
- Rust
- Terraform

Global defaults in `.config/mise/config.toml`, override per-project with `.mise.toml`.

### Git-Tool

[Git-Tool](https://git-tool.sierrasoftworks.com/) is installed from source with Cargo during full/core setup once Rust is available. Its config lives in `.config/git-tool/git-tool.yml`, with `GITTOOL_CONFIG` exported by the shell config and `gt` set up as an alias.

## Install Options

The installer presents a menu:

```
1) Full installation     (recommended for new machines)
2) Core tools only       (shell, git, editor, k8s, cloud)
3) Extras only           (media, networking, build tools)
4) Custom                (choose components)
5) Exit
```

For automation/CI:

```bash
./install_macos.sh --yes
```

## Linux

```bash
cd ~/.dotfiles
./install_linux.sh
stow .
```

## Windows

See [windows/README.md](windows/README.md)

## CI

`main` is what the one-line installers download, so changes get checked before they land there. Three layers, each runnable locally:

```bash
mise run ci            # static: shellcheck, fish/zsh/bash syntax, stylua, schema checks, stow dry run, gitleaks
mise run smoke         # behaviour: stow into an empty $HOME, start fish/zsh/bash/git/tmux/mise/nvim
mise run e2e:linux     # the real install_linux.sh in a clean Ubuntu container (needs docker)
mise tasks             # every individual check
```

- `ci.yml` runs the first two on every PR (smoke on Linux and macOS) and exposes one `CI passed` job, the check the branch ruleset requires.
- `e2e.yml` runs the Linux installer on every PR (`server` preset) and weekly for all presets, so upstream breakage shows up without a commit. The macOS installer is manual-only (`workflow_dispatch`).
- The toolchain is pinned in `.mise.toml`, which is not symlinked (see `.stow-local-ignore`). `fish`, `zsh`, `stow` and `tmux` have no mise backend and come from apt or brew.
- Known secret-scan findings live in `.gitleaksignore`.
- Renovate (`renovate.json`, same setup as the other SpechtLabs repos) keeps the pinned tools and GitHub Actions current. Digest, patch and minor updates merge themselves once `CI passed` is green; majors wait for approval on the Dependency Dashboard issue. Auto-merge only waits for CI if the `CI passed` check is required in a branch ruleset, and the repo must allow auto-merge.
- `mise run hooks:install` turns on the pre-commit hook in `.githooks/`, which runs gitleaks on staged changes before every commit. It refuses to commit if gitleaks can't run; `git commit --no-verify` skips it.

## Structure

```
.dotfiles/
├── .Brewfile*            # Homebrew packages
├── .config/
│   ├── fish/             # Fish shell
│   ├── nvim/             # Neovim (LazyVim)
│   ├── mise/             # Runtime version manager
│   ├── oh-my-posh/       # Prompt themes
│   ├── tmux/             # Terminal multiplexer
│   └── ...
├── fonts/                # FiraCode + Nerd Fonts
├── install_macos.sh      # macOS bootstrap
└── install_linux.sh      # Linux bootstrap
```
