# Overlay with the tools that are not in nixpkgs. Each one is pinned to a
# release; bump `version` and the hashes together (CI rebuilds them).
final: prev: {
  git-tool = final.callPackage ./git-tool.nix { };
  sigil = final.callPackage ./sigil.nix { }; # SpechtLabs/sigil; shadows nixpkgs' ebook editor of the same name
  mmdr = final.callPackage ./mmdr.nix { };
  tailremote = final.callPackage ./tailremote.nix { }; # macOS only
  gnu-prefixed = final.callPackage ./gnu-prefixed.nix { };
}
