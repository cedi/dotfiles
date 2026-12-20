# GNU userland under g-prefixed names (gsed, gtar, gfind, …), the way Homebrew
# installs it on macOS. nixpkgs' gnused, gnutar & co. install the plain names,
# which would shadow the BSD tools that macOS scripts expect.
{
  lib,
  runCommand,
  coreutils-prefixed,
  findutils,
  gnutar,
  gnused,
  gawk,
  gnugrep,
  gnumake,
  getopt,
}:

let
  links = {
    gsed = "${gnused}/bin/sed";
    gtar = "${gnutar}/bin/tar";
    gawk = "${gawk}/bin/gawk";
    ggrep = "${gnugrep}/bin/grep";
    gegrep = "${gnugrep}/bin/egrep";
    gfgrep = "${gnugrep}/bin/fgrep";
    gfind = "${findutils}/bin/find";
    gxargs = "${findutils}/bin/xargs";
    glocate = "${findutils}/bin/locate";
    gupdatedb = "${findutils}/bin/updatedb";
    gmake = "${gnumake}/bin/make";
    # Homebrew's gnu-getopt is keg-only; give it a prefixed name instead.
    ggetopt = "${getopt}/bin/getopt";
  };
in
runCommand "gnu-prefixed" { meta.platforms = lib.platforms.darwin; } ''
  mkdir -p $out/bin
  ${lib.concatStrings (lib.mapAttrsToList (name: target: "ln -s ${target} $out/bin/${name}\n") links)}
  # coreutils-prefixed already ships its tools as gls, gcp, gdate, …
  for f in ${coreutils-prefixed}/bin/*; do ln -s "$f" $out/bin/; done
''
