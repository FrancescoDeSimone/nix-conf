{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.filebrowser = {
    name = "Filebrowser";
    group = "Daily";
    description = "Web file manager";
    icon = "mdi-folder-multiple-outline";
    host = "filebrowser.${nginxLib.internalDomain}";
  };

  services.filebrowser = {
    enable = true;
    user = "root";
    group = "wheel";
    settings = {
      database = "/var/lib/filebrowser/filebrowser.db";
      root = "/";
      port = config.my.services.filebrowser.port;
    };
    openFirewall = false;
  };

  services.nginx.virtualHosts."filebrowser.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.filebrowser.port}/";
    vhostConfig = nginxLib.defaultAppVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
