# The work Mac (zoe): tools from zoe's Homebrew that are public. Celonis-internal
# tools, taps and config go in a private flake that builds on this one
# (`self.lib.mkDarwin` with extraModules), never in this public repo.
#
# zoe's versioned formulae (node@20, go@1.24, helm@3, tfenv, asdf) are per-repo
# toolchains: they move to the .mise.toml of the repos that need them.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    act
    agg
    ansible
    cargo-nextest
    gemini-cli
    k3d
    k3sup
    kubeconform
    kubie
    kustomize
    libpq
    markdownlint-cli2
    oci-cli
    pandoc
    pi-coding-agent
    somo
    vale
    yamllint
  ];
}
