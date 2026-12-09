# Traccar server + web UI, from the official release zip.
#
# nixpkgs still ships 6.15.2 (nixos-26.05) and 6.16.0 (unstable), while
# upstream is at 6.17.0 — the web dashboard that ships inside the zip is the
# part that is actually seen, so it is pinned here rather than waiting for
# nixpkgs. Same expression as nixpkgs' traccar package, with the version and
# the release hash moved forward.
{
  fetchzip,
  lib,
  stdenvNoCC,
  makeWrapper,
  openjdk,
}:
stdenvNoCC.mkDerivation rec {
  pname = "traccar";
  version = "6.17.0";

  nativeBuildInputs = [makeWrapper];

  src = fetchzip {
    stripRoot = false;
    url = "https://github.com/traccar/traccar/releases/download/v${version}/traccar-other-${version}.zip";
    # The hash of the unpacked tree, as fetchzip computes it (not the digest
    # of the zip file itself, which is what GitHub reports).
    hash = "sha256-Rq1IBmnmIMvnunL/iX0BKRzK1hEaT+PfRWRjPuOqrW4=";
  };

  installPhase = ''
    runHook preInstall

    # lib/ (the jars), schema/ (the database changelogs), templates/ (the
    # reports) and web/ (the dashboard) — the last one is the web UI.
    for dir in lib schema templates web ; do
      mkdir -p $out/$dir
      cp -a $dir $out
    done

    mkdir -p $out/share/traccar
    install -Dm644 tracker-server.jar $out

    makeWrapper ${openjdk}/bin/java $out/bin/traccar \
      --add-flags "-jar $out/tracker-server.jar"

    runHook postInstall
  '';

  meta = {
    description = "Open source GPS tracking system";
    homepage = "https://www.traccar.org/";
    sourceProvenance = with lib.sourceTypes; [binaryBytecode];
    license = lib.licenses.asl20;
    mainProgram = "traccar";
  };
}
