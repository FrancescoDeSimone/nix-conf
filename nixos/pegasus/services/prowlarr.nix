{
  pkgs,
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.prowlarr = {
    name = "Prowlarr";
    group = "Media";
    description = "Indexer management";
    icon = "mdi-radar";
    host = "prowlarr.${nginxLib.internalDomain}";
  };

  services.prowlarr = {
    package = pkgs.unstable.prowlarr;
    enable = true;
    settings.server.port = config.my.services.prowlarr.port;
    openFirewall = false;
  };

  services.nginx.virtualHosts."prowlarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.prowlarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    websockets = true;
    locationExtraConfig = ''
      proxy_read_timeout 300s;
    '';
    tls = nginxLib.internalDomain;
  };
}
