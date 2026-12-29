{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-server-image";
    # 1.23.0 replaces the Kotlin server (archived; 1.22.0 was its last
    # release) with the Go server, published as typetype-server-go: one
    # static binary at /ko-app/typetype-server in a distroless/ko image.
    imageName = "ghcr.io/typetype-video/typetype-server-go";
    # TypeType 1.25.0-rc.15: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:435c622d2f621c48f26fe27fa94acfe5dde3a6f371a89582cf5f696b913b908d";
    sha256 = "sha256-uWiWcdKhvjIST19Xiv3LKBbaso+VXA0rM0Z3lMv14EQ=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-server";
    version = "1.25.0-rc.15";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      ln -s "${rootfs}/ko-app/typetype-server" $out/bin/typetype-server
      runHook postInstall
    '';

    # The binary embeds its build stamp; the digest pins byte-identical layers.
    passthru.imageDigest = "435c622d2f621c48f26fe27fa94acfe5dde3a6f371a89582cf5f696b913b908d";

    meta = {
      description = "TypeType self-hosted video platform API server (pinned image artifact)";
      license = lib.licenses.gpl3;
    };
  }
