{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-web-image";
    imageName = "ghcr.io/typetype-video/typetype";
    # TypeType 1.25.0-rc.16: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:fc12f5f5a8a5950a4b55af7a08c47e15db5e7d2cca4b01b787e7cd4229d988e8";
    sha256 = "sha256-gYjlcw/DSMbZDoqPJ658ajxLSjPq+dztj73hy15sl+M=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-web";
    version = "1.25.0-rc.16";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      ln -s "${rootfs}/usr/share/nginx/html" $out/html
      runHook postInstall
    '';

    meta = {
      description = "TypeType web frontend (pinned image artifact)";
      license = lib.licenses.gpl3;
    };
  }
