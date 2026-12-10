{
  config,
  nginxLib,
  ...
}: {
  services.lidarr = {
    enable = true;
    openFirewall = false;
    settings.server.port = config.my.services.lidarr.port;
    user = "thinkcentre";
    group = "lidarr";
  };

  services.nginx.virtualHosts."lidarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.lidarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
