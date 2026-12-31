{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

# The signed, notarized release build. macOS ties the Screen Recording and
# Accessibility grants to that signature, so the bundle must stay untouched.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "tailremote";
  version = "2.4.0";

  src = fetchurl {
    url = "https://github.com/LewisOrton/tailremote/releases/download/v${finalAttrs.version}/TailRemote-${finalAttrs.version}-arm64.zip";
    hash = "sha256-hAF0eC82H7aV5QQIWkN86R5YRyP/I4Dxn1zvLPOkCZ8=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true; # stripping would break the signature

  # The CLI is the app's own binary. Run the copy nix-darwin puts in
  # /Applications/Nix Apps, not the one in the store: its path survives updates.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications $out/bin
    cp -R TailRemote.app $out/Applications/
    cat > $out/bin/tailremote <<'SH'
    #!/bin/sh
    exec "/Applications/Nix Apps/TailRemote.app/Contents/MacOS/TailRemote" "$@"
    SH
    chmod +x $out/bin/tailremote
    runHook postInstall
  '';

  meta = {
    description = "Remote desktop host for browsers, over Tailscale or LAN";
    homepage = "https://github.com/LewisOrton/tailremote";
    license = lib.licenses.agpl3Only;
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "tailremote";
  };
})
