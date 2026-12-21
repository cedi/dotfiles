# zoe: work MacBook Pro (M4 Max), managed by Kandji, behind Zscaler.
{ lib, ... }:
{
  # Celonis-internal formulae, taps and casks are installed on zoe but can't be
  # declared in this public repo, so Homebrew must not remove what it doesn't
  # know. Back to "uninstall" once they live in the private flake (phase 4).
  homebrew.onActivation.cleanup = lib.mkForce "none";

  homebrew.casks = [ "grok-build-app" ];

  homebrew.masApps = {
    "1Password for Safari" = 1569813296;
    "GarageBand" = 682658836;
    "iMovie" = 408981434;
    "Keynote" = 409183694;
    "Numbers" = 409203825;
    "Pages" = 409201541;
    "keymapp" = 6472865291;
    "Screens 5" = 1663047912;
    "Remote Desktop Scanner" = 1605485521;
  };

  # Zscaler intercepts TLS, so Nix needs its root CA to reach the binary
  # caches. The bundle is created before the first switch (docs/nix-migration.md).
  nix.settings.ssl-cert-file = "/etc/nix/ca-bundle-zscaler.pem";
}
