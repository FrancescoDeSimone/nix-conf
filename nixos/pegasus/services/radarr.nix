{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.radarr = {
    name = "Radarr";
    group = "Media";
    description = "Movie library automation";
    icon = "mdi-movie-open-outline";
    host = "radarr.${nginxLib.internalDomain}";
  };

  services.radarr = {
    enable = true;
    settings.server.port = config.my.services.radarr.port;
    openFirewall = false;
    user = "thinkcentre";
  };

  services.nginx.virtualHosts."radarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.radarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
