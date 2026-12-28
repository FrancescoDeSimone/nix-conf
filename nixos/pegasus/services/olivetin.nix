{
  config,
  pkgs,
  nginxLib,
  ...
}: {
  my.homepage.services.olivetin = {
    name = "OliveTin";
    group = "Utilities";
    description = "Self-service server actions";
    icon = "mdi-console";
    host = "olivetin.${nginxLib.internalDomain}";
  };

  services.olivetin = {
    enable = true;
    package = pkgs.olivetin-3k;
    settings = {
      ListenAddressSingleHTTPFrontend = "127.0.0.1:${toString config.my.services.olivetin.port}";
      listenAddressSingleHTTPFrontend = "127.0.0.1:${toString config.my.services.olivetin.port}";
      actions = [
        {
          title = "Reboot server";
          icon = "power";
          shell = "systemctl reboot";
        }
      ];
    };
  };

  services.nginx.virtualHosts."olivetin.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.olivetin.port}/";
    vhostConfig = nginxLib.defaultAppVhostConfig;
    websockets = true;
    tls = nginxLib.internalDomain;
  };
}
