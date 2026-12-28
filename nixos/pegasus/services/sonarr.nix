{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.sonarr = {
    name = "Sonarr";
    group = "Media";
    description = "Series library automation";
    icon = "mdi-television-classic";
    host = "sonarr.${nginxLib.internalDomain}";
  };

  services.sonarr = {
    enable = true;
    openFirewall = false;
    settings.server.port = config.my.services.sonarr.port;
    user = "thinkcentre";
  };

  services.nginx.virtualHosts."sonarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.sonarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
