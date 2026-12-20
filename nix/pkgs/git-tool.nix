{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  aws-lc,
  dbus,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "git-tool";
  version = "4.0.1";

  src = fetchFromGitHub {
    owner = "SierraSoftworks";
    repo = "git-tool";
    tag = "v${finalAttrs.version}";
    hash = "sha256-QkDF+JU8yC8Y+8DCvoO1cfVTy13kUQIUVe6hkFycwpU=";
  };

  cargoHash = "sha256-KbxFkrBbMGK4D7B5GhW9k82LkAV7OSC/+ADk3deC2Qk=";

  nativeBuildInputs = [ pkg-config ];
  # rustls' crypto (aws-lc-sys) links the system AWS-LC; keyring's
  # secret-service backend talks to D-Bus on Linux.
  buildInputs = [ aws-lc ] ++ lib.optionals stdenv.hostPlatform.isLinux [ dbus ];

  # The test suite clones repositories and calls the GitHub API.
  doCheck = false;

  meta = {
    description = "Manage your git repositories and the shells you open in them";
    homepage = "https://github.com/SierraSoftworks/git-tool";
    license = lib.licenses.mit;
    mainProgram = "git-tool";
  };
})
