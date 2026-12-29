{inputs, ...}: {
  imports = [
    ../common
    ./hardware.nix
    # ./disks.nix
    ./filesystem.nix
    ./user.nix

    ./applications.nix
    ./services.nix
    ./cron.nix

    inputs.agenix.nixosModules.default
    inputs.home-manager.nixosModules.home-manager
    inputs.catppuccin.nixosModules.default
  ];

  networking.hostName = "pegasus";

  system.autoUpgrade = {
    enable = true;
    flake = inputs.self.outPath;
  };
  security.tpm2.enable = false;

  age.identityPaths = ["/home/thinkcentre/.config/age/agenix-pq-identity"];

  age.secrets = {
    provider.file = ../../secrets/provider.age;
    ddns = {
      file = ../../secrets/ddns.age;
      mode = "0400";
    };
    slskd.file = ../../secrets/slskd.age;
    hoarder.file = ../../secrets/hoarder.age;
    govd.file = ../../secrets/govd.age;
    qui.file = ../../secrets/qui.age;
    lidarr.file = ../../secrets/lidarr.age;
    "adguard-admin".file = ../../secrets/adguard-admin.age;
    "9router-admin".file = ../../secrets/9router-admin.age;
    telegram = {
      file = ../../secrets/telegram.age;
      owner = "grafana";
      group = "grafana";
    };
    "telegram-qbittorrent" = {
      file = ../../secrets/telegram.age;
      owner = "thinkcentre";
      group = "thinkcentre";
    };
    "qbittorrent-api" = {
      file = ../../secrets/qbittorrent-api.age;
      owner = "thinkcentre";
      group = "thinkcentre";
    };
    "tailscale-exporter-api-key" = {
      file = ../../secrets/tailscale-exporter-api-key.age;
      owner = "tailscale-exporter";
      group = "tailscale-exporter";
      mode = "0400";
    };
    "headplane-cookie-secret" = {
      file = ../../secrets/headplane-cookie-secret.age;
      owner = "headscale";
      group = "headscale";
      mode = "0400";
    };
    "chatto-admin" = {
      file = ../../secrets/chatto-admin.age;
      mode = "0400";
    };
    "ytdl-bot" = {
      file = ../../secrets/ytdl-bot.age;
      mode = "0400";
    };
    "deemix-arl" = {
      file = ../../secrets/deemix-arl.age;
      mode = "0400";
    };
    "owntracks-ingest" = {
      file = ../../secrets/owntracks-ingest.age;
      owner = "nginx";
      group = "nginx";
      mode = "0400";
    };
    "grafana-secret-key" = {
      file = ../../secrets/grafana-secret-key.age;
      owner = "grafana";
      group = "grafana";
      mode = "0400";
    };
    "speedtest-admin" = {
      file = ../../secrets/speedtest-admin.age;
      owner = "speedtest-tracker";
      group = "speedtest-tracker";
      mode = "0400";
    };
    "nimbo-smtp" = {
      file = ../../secrets/nimbo-smtp.age;
      mode = "0400";
    };
    "tdarr-server-env" = {
      file = ../../secrets/tdarr-server-env.age;
      owner = "thinkcentre";
      group = "thinkcentre";
      mode = "0400";
    };
    "tdarr-node-env" = {
      file = ../../secrets/tdarr-node-env.age;
      owner = "thinkcentre";
      group = "thinkcentre";
      mode = "0400";
    };
  };

  systemd = {
    coredump.enable = false;
    services.systemd-journal-flush.enable = false;
    targets.sleep.enable = false;
    targets.suspend.enable = false;
    targets.hibernate.enable = false;
    targets.hybrid-sleep.enable = false;
  };

  system.stateVersion = "25.11";
  networking.networkmanager.enable = true;
}
