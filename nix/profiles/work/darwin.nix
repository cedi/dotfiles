# The work Mac (zoe): public casks only, see home.nix next to this file.
_: {
  homebrew.casks = [
    "cursor"
    "deskpad"
    "meetingbar"
  ];

  homebrew.brews = [ "jwt-ui" ]; # not in nixpkgs
}
