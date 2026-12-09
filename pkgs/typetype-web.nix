{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-web-image";
    imageName = "ghcr.io/typetype-video/typetype";
    # TypeType 1.22.0: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:b2161d6b226cb197faf935ce27287e203cffb44e43150d851d1f61d52d34c563";
    sha256 = "sha256-rW6T4FbRrl8hsPofWOanhqurGFv1vuSstHf5IvaYOu4=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-web";
    version = "1.22.0";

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
