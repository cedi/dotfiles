# zoe: work MacBook Pro (M4 Max), managed by Kandji, behind Zscaler.
_: {
  homebrew.casks = [ "grok-build-app" ];

  homebrew.masApps = {
    "1Password for Safari" = 1569813296;
    "keymapp" = 6472865291;
    "Screens 5" = 1663047912;
    "Remote Desktop Scanner" = 1605485521;
  };

  # Zscaler intercepts TLS, so Nix needs its root CA to reach the binary
  # caches. The bundle is created before the first switch (docs/nix-migration.md).
  nix.settings.ssl-cert-file = "/etc/nix/ca-bundle-zscaler.pem";
}
