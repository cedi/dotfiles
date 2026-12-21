# Moving to Nix

The dotfiles are moving from stow + Homebrew + mise to a Nix flake: nix-darwin
on the Macs, home-manager on every machine. It happens one machine at a time.

| Phase | Machine     | What changes                                                        | Status  |
| ----- | ----------- | ------------------------------------------------------------------- | ------- |
| 0     | none        | The flake, CI for it, packages for what nixpkgs lacks               | done    |
| 1     | all Macs    | Nix installs the tools and fonts; Homebrew keeps only casks         | done    |
| 2     | all Macs    | home-manager links the config files; macOS defaults and Dock        | done    |
| 3     | nyx         | `nix.linux-builder` for the Raspberry Pis                           | planned |
| 4     | zoe         | Celonis-only bits in a private flake; Homebrew cleanup on zoe too   | done    |
| 5     | Linux boxes | home-manager via `nix/bootstrap-linux.sh`, run by Buckle            | done    |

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

The Linux boxes use `homeConfigurations.<preset>-<user>-<arch>`: preset `server`
(every box) or `core` (adds Kubernetes tools and git-tool: the jumphost), user
`pi`, `cedi` or `root`, arch `aarch64` or `x86_64`.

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

### 5. What changed for the tools

- Every global tool comes from Nix. `.config/mise/config.toml` limits its
  `[tools]` to `os = ["linux"]`, so on a Mac mise only provides what a repo's
  `.mise.toml` asks for; `mise prune` removes the old global installs.
- `homebrew.onActivation.cleanup = "uninstall"`: the switch removes every
  formula, cask and tap that isn't declared, which takes out the formulae Nix
  replaced. zoe keeps `"none"` until its Celonis-only formulae are declared in
  the private flake (phase 4); its duplicates were removed by hand.
- Fonts come from `fonts.packages` (`/Library/Fonts/Nix Fonts`); the copies
  `install_macos.sh` once put in `~/Library/Fonts` are gone.
- The Brewfiles, `install_macos.sh` and `fonts/` are deleted.

### Undo

- **Back one step**: `sudo darwin-rebuild --rollback`.
- **Everything**: remove nix-darwin first (`sudo darwin-uninstaller`), then Nix (`sudo /nix/nix-installer uninstall`). Removing Nix while nix-darwin is still installed breaks network requests ([installer quirk](https://github.com/NixOS/nix-installer/blob/main/docs/quirks.md)).

## Later phases

- **Phase 2**:
  - home-manager links the config directories with `mkOutOfStoreSymlink`, so editing a file in the repo stays live, as with stow. This happens one directory at a time, and stow goes when the last one has moved.
  - `setup_macos_defaults.sh` moved to `system.defaults`, and `setup_dock.sh` to `system.defaults.dock.persistent-apps`. What they did that isn't a preference (Remote Login, login items, Night Shift, Raycast's settings) is in `setup_macos.sh`.
  - Done on zia, nyx and zoe. A host opts in with `dotfiles.macos.enable` (`nix/darwin/macos.nix`) and `home-manager.users.<user>.dotfiles.links.enable` (`nix/home/links.nix`), and lists its Dock apps in its host file. The defaults are zia's; nyx and zoe override what they have differently (`dotfiles.macos.controlCenter`, `dotfiles.macos.spotlightShortcuts`, `system.defaults.*`).
  - `dotfiles.links.paths` lists what gets linked; it defaults to zia's list. nyx and zoe set their own: where `$HOME` keeps files of its own in a directory (zoe's Celonis files in `~/.claude/rules`, `~/.config/mise`, `~/.config/opencode`), the repo's files are linked, not the directory. A new config file or directory is linked only once it's in the list. The build fails if a listed path is gone from the repo, or lies inside another listed path (its link would be written into the repo).
  - home-manager moves whatever it replaces to `<path>.pre-nix`.
- **Phase 4**:
  - Done. zoe's Celonis-only taps, formulae, casks and config files are in a private flake. It takes this repo as an input and calls `inputs.dotfiles.lib.mkDarwin { …; extraModules = [ … ]; extraHomeModules = [ … ]; }`, so nothing internal lands here, and it sets `onActivation.cleanup` back to `"uninstall"`.
  - zoe switches from that flake's checkout, never from this repo: `sudo darwin-rebuild switch --flake ~/.dotfiles.work#zoe`. A change here reaches zoe once the private flake's lock follows it (`nix flake update dotfiles` there). `darwinConfigurations.zoe` here stays, as the public part CI builds.
  - The Homebrew formulae Nix provides are gone from zoe (257 down to 95).
  - Still to do: zoe's versioned formulae (`node@20`, `go@1.24`, `helm@3`, `tfenv`, `asdf`) move to the `.mise.toml` of the repos that need them.
- **Phase 5**: SpechtLabs/homelab's dotfiles module runs `nix/bootstrap-linux.sh <admin_user> <preset>` once per pinned commit. A per-host `dotfiles_method` moves hosts from the old `install_linux.sh` (kept at a frozen commit) to Nix one at a time; the module also removes what `install_linux.sh` left outside any package manager (its apt repositories and packages, `/usr/local/bin`). 32-bit (armv7l) boards would have no binary cache; there are none in the fleet.
  - Done on every host with an NVMe or SSD root (SpechtLabs/homelab#81, #85). jumphost uses the `core` preset; the rest use `server`, which comes entirely from the binary cache. The store is about 3 GB after garbage collection; `bootstrap-linux.sh` collects after the build, and a weekly home-manager timer after that.
  - Left on `legacy`: `clusterpi-worker1` to `4`, which boot from SD cards with 6–9 GB free (worker2's card corrupts writes). They move once their cards are replaced; `dotfiles_method: legacy` and `install_linux.sh` at `dotfiles_legacy_ref` go with them.
