{
  imports = [
    ./services/ports.nix
    ./services/homepage-lib.nix
    ./services/observability
    ./services/anubis.nix
    # ./services/docker.nix
    ./services/filebrowser.nix
    ./services/git.nix
    ./services/homepage.nix
    ./services/jellyfin.nix
    ./services/jellyseer.nix
    ./services/tdarr.nix
    ./services/opencloud.nix
    ./services/traccar.nix
    ./services/typetype.nix
    ./services/nginx-lib.nix
    ./services/it-tools.nix
    ./services/paint.nix
    ./services/nginx.nix
    ./services/prowlarr.nix
    ./services/olivetin.nix
    # ./services/kasm.nix
    # ./services/govd.nix
    ./services/radarr.nix
    ./services/scrutiny.nix
    ./services/sonarr.nix
    ./services/stirling-pdf.nix
    ./services/microbin.nix
    ./services/qbittorrent.nix
    ./services/ollama.nix
    ./services/9router.nix
    ./services/opengym.nix
    ./services/openNutrition.nix
    ./services/medikeep.nix
    ./services/karakeep.nix
    ./services/flaresolverr.nix
    ./services/speedtesttracker.nix
    ./services/headscale.nix
    ./services/headplane.nix
    ./services/bield.nix
    ./services/tailscale-exporter.nix
    # ./services/bypass.nix
    ./services/lidarr.nix
    ./services/adguard.nix
    ./services/ytdl-bot.nix
    ./services/deemix.nix
    ./services/deemix-arr.nix
    ./services/nimbo.nix
  ];

  services = {
    openssh.enable = true;
    smartd.enable = true;
    logrotate.enable = true;
    journald.settings.Journal.Storage = "volatile";
    journald.settings.Journal.ForwardToSyslog = false;
  };
}
