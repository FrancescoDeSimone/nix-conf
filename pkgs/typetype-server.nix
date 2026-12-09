{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-server-image";
    imageName = "ghcr.io/typetype-video/typetype-server";
    # TypeType 1.22.0: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:6a98056bcc46f61b56bc5365e3e0cf8817f75eaf9642aa8e9aa42d686a64c16c";
    sha256 = "sha256-Qd3OaXcGoj0wMxPCBamMitc1ZA5AysbNndjKNisGO/8=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-server";
    version = "1.22.0";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib
      cp "${rootfs}/app/app.jar" $out/lib/typetype-server-all.jar
      runHook postInstall
    '';

    # The jar embeds its build stamp; the digest pins byte-identical layers.
    passthru.imageDigest = "6a98056bcc46f61b56bc5365e3e0cf8817f75eaf9642aa8e9aa42d686a64c16c";

    meta = {
      description = "TypeType self-hosted video platform API server (pinned image artifact)";
      license = lib.licenses.gpl3;
    };
  }
