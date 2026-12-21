{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-web-image";
    imageName = "ghcr.io/typetype-video/typetype";
    # TypeType 1.24.1: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:7a49151abddc97516b8287e1bf09e30fde0a7b896a193e18886277b066728040";
    sha256 = "sha256-rlCwxl2MvZ7CQOotw0yMaO/fHMDyT0woad7kimYQ0eA=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-web";
    version = "1.24.1";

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
