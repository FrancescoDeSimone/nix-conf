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
    # TypeType 1.24.1: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:e7ad7eccd6841bb7840c6e57eb5c4cedfdc4336230dbd0594b21d77d4a99bd52";
    sha256 = "sha256-YnEoXub2efSMZs2ffT05IbkBHIonhWmqWK/mHsWhn4I=";
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-server";
    version = "1.24.1";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      ln -s "${rootfs}/ko-app/typetype-server" $out/bin/typetype-server
      runHook postInstall
    '';

    # The binary embeds its build stamp; the digest pins byte-identical layers.
    passthru.imageDigest = "e7ad7eccd6841bb7840c6e57eb5c4cedfdc4336230dbd0594b21d77d4a99bd52";

    meta = {
      description = "TypeType self-hosted video platform API server (pinned image artifact)";
      license = lib.licenses.gpl3;
    };
  }
