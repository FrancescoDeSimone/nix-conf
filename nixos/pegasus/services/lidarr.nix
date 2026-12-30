{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.lidarr = {
    name = "Lidarr";
    group = "Media";
    description = "Music library automation";
    icon = "mdi-music-note-eighth";
    host = "lidarr.${nginxLib.internalDomain}";
  };

  services.lidarr = {
    enable = true;
    openFirewall = false;
    settings.server.port = config.my.services.lidarr.port;
    user = "thinkcentre";
    group = "lidarr";
  };

  systemd.services.lidarr.serviceConfig.ProtectHome = "yes";

  services.nginx.virtualHosts."lidarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.lidarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
