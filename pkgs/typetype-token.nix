{
  lib,
  pkgs,
  stdenvNoCC,
}: let
  inherit (pkgs.callPackage ./typetype-rootfs.nix {}) mkTypetypeImageRootfs;

  rootfs = mkTypetypeImageRootfs {
    name = "typetype-token-image";
    imageName = "ghcr.io/typetype-video/typetype-token";
    # TypeType 1.25.0-rc.2: regenerate with the skopeo inspect command in
    # pkgs/typetype-rootfs.nix.
    imageDigest = "sha256:8a31d54552d1e90348c5b37cc00918c2c4ec55f4bff7c2e59d823215c0d78d0d";
    sha256 = "sha256-P9ZYTtp/CAp6ZC0xse0mw/Cwg+Ee3nrvmg+QtBaUmRo=";
    # The writable-bind target (<image>/.cache, see passthru.image below):
    # it has to pre-exist in the store output because nspawn cannot create it
    # once /nix/store is mounted read-only in the container.
    extraDirs = [".cache"];
  };
in
  stdenvNoCC.mkDerivation {
    pname = "typetype-token";
    version = "1.25.0-rc.2";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin $out/apps/token
      # dist --external playwright needs the production node_modules next to it.
      ln -s "${rootfs}/app/dist" $out/apps/token/dist
      ln -s "${rootfs}/app/node_modules" $out/apps/token/node_modules
      # Bun 1.4.5 from the image: upstream dist targets this exact runtime.
      ln -s "${rootfs}/usr/local/bin/bun" $out/bin/bun
      # Playwright resolves browsers by registry revision under this path.
      ln -s "${rootfs}/ms-playwright" $out/ms-playwright
      # Chromium's shared libraries (arena of libnss3/libgbm/...) shipped in
      # the runner image; the service points LD_LIBRARY_PATH at this dir.
      ln -s "${rootfs}/usr/lib/x86_64-linux-gnu" $out/syslibs

      runHook postInstall
    '';

    passthru = {
      browserEnv = {
        PLAYWRIGHT_BROWSERS_PATH = "${rootfs}/ms-playwright";
      };
      syslibs = "${rootfs}/usr/lib/x86_64-linux-gnu";
      image = rootfs;
    };

    meta = {
      description = "TypeType token service (BotGuard/subtitles; pinned image artifacts)";
      license = lib.licenses.gpl3;
    };
  }
