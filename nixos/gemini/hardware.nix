{
  pkgs,
  config,
  lib,
  ...
}: {
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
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

  # Wake-on-LAN from S5 on enp2s0; USB wakeup lets external keyboard resume.
  networking.interfaces.enp2s0.wakeOnLan.enable = true;
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
  '';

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
