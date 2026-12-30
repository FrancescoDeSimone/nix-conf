# Bield, from the upstream release tarball.
{
  fetchurl,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation rec {
  pname = "bield";
  version = "0.12.0";

  src = fetchurl {
    url = "https://github.com/manasseh-fikadu/bield/releases/download/v${version}/bield_${version}_linux_amd64.tar.gz";
    hash = "sha256-nFcJotGfdQZAbqJApkJSsaoCWzQ0g+p2lR1xFJ+PFoo=";
  };

  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 bield $out/bin/bield
    install -Dm644 LICENSE $out/share/doc/bield/LICENSE

    runHook postInstall
  '';

  meta = {
    description = "Self-hosted control plane for every machine on your tailnet";
    homepage = "https://github.com/manasseh-fikadu/bield";
    license = lib.licenses.agpl3Plus;
    platforms = ["x86_64-linux"];
    mainProgram = "bield";
  };
}
