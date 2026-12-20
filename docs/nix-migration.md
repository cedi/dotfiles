# Moving to Nix

The dotfiles are moving from stow + Homebrew + mise to a Nix flake: nix-darwin
on the Macs, home-manager on every machine. It happens one machine at a time,
and stow, the Brewfiles and the install scripts keep working until the last
machine has moved.

| Phase | Machine     | What changes                                                        | Status  |
| ----- | ----------- | ------------------------------------------------------------------- | ------- |
| 0     | none        | The flake, CI for it, packages for what nixpkgs lacks               | done    |
| 1     | zia         | Nix installs the tools; stow still links the config files           | next    |
| 2     | zia         | home-manager links the config files; macOS defaults, Dock and fonts | planned |
| 3     | nyx         | Same as zia, plus `nix.linux-builder` for the Raspberry Pis         | planned |
| 4     | zoe         | The work profile; Celonis-only bits in a private flake              | planned |
| 5     | Linux boxes | home-manager on Ubuntu and Raspberry Pi OS                          | planned |

## Layout

```text
flake.nix              inputs, the machines, packages, formatter
flake.lock             every input pinned; Renovate refreshes it weekly
nix/lib/               mkDarwin and mkHome
nix/darwin/            every Mac: Nix settings, shells, Homebrew
nix/home/              every machine: home-manager and the shared packages
nix/profiles/<name>/   darwin.nix (Macs only) and/or home.nix, per profile
nix/hosts/<host>.nix   what only one Mac has
nix/pkgs/              tools that are not in nixpkgs
```

A machine is a host, a user and a list of profiles (`flake.nix`):

| Host | User       | Profiles              |
| ---- | ---------- | --------------------- |
| zia  | `cedi`     | workstation, personal |
| nyx  | `cedi`     | workstation, personal |
| zoe  | `c.specht` | workstation, work     |

The Linux boxes use `homeConfigurations.server-aarch64` or `server-x86_64`.

## Where a tool goes

- **On every machine**: `nix/home/packages.nix`.
- **On the Macs I work at**: `nix/profiles/workstation/home.nix`.
- **Work only**: `nix/profiles/work/`. If it is Celonis-internal, it goes in the private flake, never in this public repo.
- **A GUI app**: a cask in the `darwin.nix` of the profile or host. 1Password, OrbStack and Tailscale stay casks for good. Other apps can move to nixpkgs later, one at a time.
- **Only for one repo**: that repo's `.mise.toml`. mise doesn't install global tools any more.
- **Not in nixpkgs**: a package in `nix/pkgs/`. Look for a Homebrew formula first if it's a niche Mac tool.

## Day to day

```sh
sudo darwin-rebuild switch --flake ~/.dotfiles#zia   # apply (name the host: Bonjour can rename the Mac)
sudo darwin-rebuild --rollback                       # back to the previous generation
nix flake update                                     # what Renovate's weekly PR does
nix fmt                                              # nixfmt
```

To bump a package in `nix/pkgs/`, change `version`, set both hashes to
`lib.fakeHash`, build it, and copy each `got:` hash from the error.

## Phase 1 runbook (per Mac)

`nix/bootstrap-darwin.sh` runs steps 1 to 4 unattended after one sudo prompt.
It installs Nix, builds and activates the Mac's system, and switches the login
shell. Step 5 is left for later.

```sh
sudo -v && (sudo nohup /bin/bash ~/.dotfiles/nix/bootstrap-darwin.sh nyx cedi \
  > ~/nix-bootstrap.log 2>&1 < /dev/null &)
# zoe: … bootstrap-darwin.sh zoe c.specht --zscaler …
```

The steps it runs, for doing them by hand:

### 1. Prepare

```sh
# NixOS/nix-installer#231: without a HostName the installer can fail to mount /nix.
scutil --get HostName || sudo scutil --set HostName "$(scutil --get ComputerName)"
```

On zoe only, Zscaler intercepts TLS, so Nix needs a CA bundle that includes its root:

```sh
sudo mkdir -p /etc/nix
security find-certificate -a -p /Library/Keychains/System.keychain \
  /System/Library/Keychains/SystemRootCertificates.keychain \
  | sudo tee /etc/nix/ca-bundle-zscaler.pem >/dev/null
```

### 2. Install Nix

This uses the official installer. FileVault is on on every Mac, and the
installer doesn't notice that ([NixOS/nix-installer#270](https://github.com/NixOS/nix-installer/issues/270)),
so encryption is requested explicitly:

```sh
curl -sSfL https://channels.nixos.org/nix-latest/nix-installer | sh -s -- install macos --encrypt true
# zoe: add  --ssl-cert-file /etc/nix/ca-bundle-zscaler.pem
```

Open a new terminal afterwards.

### 3. First switch

```sh
sudo nix --extra-experimental-features 'nix-command flakes' \
  run --inputs-from ~/.dotfiles nix-darwin#darwin-rebuild -- switch --flake ~/.dotfiles#zia
```

nix-darwin won't overwrite files it didn't create. If it stops at "Unexpected
files in /etc", move each listed file (`/etc/nix/nix.conf`, `/etc/zshrc`, …) to
`<file>.before-nix-darwin` and run the command again. nix-homebrew takes over
the existing `/opt/homebrew` on this switch. `homebrew.onActivation.cleanup` is
`"none"`, so nothing installed is removed.

### 4. Login shell

```sh
chsh -s /run/current-system/sw/bin/fish
```

Nix's directories now come before Homebrew's in `PATH`
(`.config/fish/conf.d/brew.fish`, `.zshrc`). A repo's `.mise.toml` still wins
inside that repo. To check, open a new terminal and run:

```sh
type -a fish nvim kubectl   # /etc/profiles/per-user/$USER/bin first
```

### 5. Remove what Nix now provides

This goes in the phase 1 PR, once zia runs on Nix:

- Empty the `[tools]` table in `.config/mise/config.toml`; its `[settings]` stay.
- Then run `mise prune` to drop the global installs.
- Uninstall the formulae from `.Brewfile.core` and `.Brewfile.extras` that Nix now installs. Keep the fdk-aac ffmpeg build and the SpechtLabs tap.
- Rewrite `.claude/rules/tool-installation.md` to say "global tools in Nix, per-repo tools in `.mise.toml`".

The Brewfiles and `install_macos.sh` stay until zoe has moved (phase 4).

### Undo

- **Back one step**: `sudo darwin-rebuild --rollback`.
- **Everything**: remove nix-darwin first (`sudo darwin-uninstaller`), then Nix (`sudo /nix/nix-installer uninstall`). Removing Nix while nix-darwin is still installed breaks network requests ([installer quirk](https://github.com/NixOS/nix-installer/blob/main/docs/quirks.md)).

## Later phases

- **Phase 2**:
  - home-manager links the config directories with `mkOutOfStoreSymlink`, so editing a file in the repo stays live, as with stow. This happens one directory at a time, and stow goes when the last one has moved.
  - `setup_macos_defaults.sh` moves to `system.defaults`, `setup_dock.sh` to `system.defaults.dock.persistent-apps` (spacers are supported), and `fonts/` to `fonts.packages`.
  - `cleanup` becomes `"uninstall"`.
- **Phase 4**:
  - zoe's Celonis-only tools, taps, casks, opencode providers and statusline go in a private flake. It takes this repo as an input and calls `inputs.dotfiles.lib.mkDarwin { …; extraModules = [ ./work-private.nix ]; }`, so nothing internal lands here.
  - zoe's versioned formulae (`node@20`, `go@1.24`, `helm@3`, `tfenv`, `asdf`) move to the `.mise.toml` of the repos that need them.
- **Phase 5**:
  - Run `home-manager switch --flake ~/.dotfiles#server-aarch64` (or `server-x86_64`). A short bootstrap installs Nix and sets fish as the login shell, which home-manager can't do. Buckle calls that instead of `install_linux.sh`.
  - Small Pis get closures built on nyx's Linux builder.
  - 32-bit (armv7l) Pis have no binary cache and stay on apt.
