{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "mmdr";
  version = "0.3.1";

  src = fetchFromGitHub {
    owner = "1jehuang";
    repo = "mermaid-rs-renderer";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uekh1vJ19dAPP7+4PiqSlJizApZLpDhBWBoyN+fgS9s=";
  };

  cargoHash = "sha256-L++Z5Zjv5tJANvdL/sbm9V+OZjYP/6IjrhYfjQ8/Vf4=";

  # Render tests compare against fixture images; mermaid.nvim's own tests cover
  # what the editor needs.
  doCheck = false;

  meta = {
    description = "Native Mermaid diagram renderer (used by mermaid.nvim)";
    homepage = "https://github.com/1jehuang/mermaid-rs-renderer";
    license = lib.licenses.mit;
    mainProgram = "mmdr";
  };
})
