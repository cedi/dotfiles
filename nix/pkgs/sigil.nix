{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "sigil";
  version = "0.8.3";

  src = fetchFromGitHub {
    owner = "SpechtLabs";
    repo = "sigil";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Ar9NYNkIqelFVzJlZrDBo3yDZmuo4Ji13d98YT5CRyE=";
  };

  vendorHash = "sha256-LeCRdC4dS+7XVOyNlFgs1bDy1NCYH0r7zLubTsX+d7s=";

  subPackages = [ "cmd/sigil" ];
  # cmd/sigil's tests run the go command against the module, which fails on the
  # vendored copy buildGoModule prepares. Upstream CI runs them.
  doCheck = false;
  env.CGO_ENABLED = 0;
  # As in .goreleaser.yaml: only the version is injected.
  ldflags = [
    "-s"
    "-w"
    "-X=main.version=${finalAttrs.version}"
  ];

  meta = {
    description = "Small, statically typed policy language for Go hosts";
    homepage = "https://github.com/SpechtLabs/sigil";
    license = lib.licenses.asl20;
    mainProgram = "sigil";
  };
})
