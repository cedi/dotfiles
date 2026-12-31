# Tool Installation Directive

Tools are installed declaratively, never ad hoc. Which mechanism applies
depends on the tool's scope:

- **Needed globally** (on PATH everywhere, every machine of a kind): add it to
  the Nix flake in `~/.dotfiles`. Use `nix/profiles/core/home.nix` for every
  machine, `nix/profiles/<profile>/home.nix` for a profile (workstation is
  every Mac; personal is zia and nyx; server), or `nix/hosts/<host>.nix` for
  one Mac. Work-only tools go in the private `~/.dotfiles.work` flake. Apply it
  on a Mac with `sudo darwin-rebuild switch --flake ~/.dotfiles#<host>`; on a
  Linux box, Buckle applies it once SpechtLabs/homelab pins the commit.
- **GUI app on a Mac**: a Homebrew cask in the matching nix-darwin
  `darwin.nix` or host file, never `brew install --cask`. nixpkgs has the app
  and it doesn't need `/Applications` or a system extension? Then prefer the
  nixpkgs package.
- **Needed by one repository** (a toolchain, linter or CLI the repo's tasks
  use): add it to that repo's `.mise.toml` with `mise use <tool>@<version>`
  and invoke it through mise (`mise exec -- <tool> ...`). Pin an exact
  version, matching the file's style, so Renovate can bump it.

Never use curl-piped install scripts (`curl ... | bash`), `brew install`,
`go install`, `cargo install`, global `npm`/`pip`/`pipx`, or other imperative
installers. If a tool is in neither nixpkgs nor a mise backend, add a package
to `nix/pkgs/`, or stop and ask the user.

## Why

Every machine is described by the flake, and every repo's toolchain by its
`.mise.toml`. Imperative installs drift between machines, and Homebrew
removes undeclared formulae and casks on the next switch.
