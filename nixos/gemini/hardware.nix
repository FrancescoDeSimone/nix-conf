{
  pkgs,
  config,
  lib,
  ...
}: {
  boot = {
    # nixpkgs pins zenpower3 at dc4f1e2d (2025-12-20), which fails on kernels
    # >= 7.2 ("implicit declaration of function 'cpuid_ecx'"). Upstream fixed
    # it in faeb1804 + ff3ab1fc; pin resolved 2026-08-23 with:
    #   nix flake prefetch github:AliEmreSenel/zenpower3/a05f47c704f550f0e94808b1d23d8eb1fbc77209
    # Drop this override once nixpkgs bumps zenpower3 past those commits.
    kernelPackages = pkgs.linuxPackages_latest.extend (_self: ksuper: {
      zenpower = ksuper.zenpower.overrideAttrs rec {
        version = "unstable-2026-07-07";
        src = pkgs.fetchFromGitHub {
          owner = "AliEmreSenel";
          repo = "zenpower3";
          rev = "a05f47c704f550f0e94808b1d23d8eb1fbc77209";
          hash = "sha256-ro40bIMPkM3rLraZaKqzB8a14zgldMIW4jSUr5GbELo=";
        };
      };
    });
    initrd.luks.cryptoModules = lib.mkIf (lib.versionAtLeast config.boot.kernelPackages.kernel.version "7.0") [
      "aes"
      "cbc"
      "xts"
      "sha256"
      "sha512"
      "af_alg"
      "algif_skcipher"
    ];
    kernelParams = [
      "acpi.ec_no_wakeup=1"
      "amdgpu.dcdebugmask=0x10"
      "zswap.enabled=1"
      "zswap.compressor=zstd"
      "zswap.zpool=zsmalloc"
      "zswap.max_pool_percent=20"
      "amdgpu.ppfeaturemask=0xffffffff"
    ];
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };

    initrd = {
      systemd.enable = true;
      availableKernelModules = ["nvme" "xhci_pci" "usb_storage" "sd_mod" "tpm_tis"];
    };

    kernel.sysctl = {
      "kernel.perf_event_paranoid" = 1;
      "vm.vfs_cache_pressure" = 50;
      "vm.swappiness" = 10;
      "kernel.kptr_restrict" = 0;
    };
  };

  hardware = {
    amdgpu.initrd.enable = false;
    tuxedo-rs = {
      enable = true;
      tailor-gui.enable = true;
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
    };
    firmware = with pkgs; [linux-firmware];
  };

  services.blueman.enable = true;
  services.power-profiles-daemon.enable = true;

  security.tpm2 = {
    enable = true;
    pkcs11.enable = true;
    tctiEnvironment.enable = true;
  };

  environment.systemPackages = with pkgs; [
    lact
    lm_sensors
  ];
}
