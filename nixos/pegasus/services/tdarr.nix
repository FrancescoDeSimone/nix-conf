{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.tdarr = {
    name = "Tdarr";
    group = "Media";
    description = "Video transcoding automation";
    icon = "mdi-movie-open-cog";
    host = "tdarr.${nginxLib.internalDomain}";
  };

  services.tdarr = {
    enable = true;
    dataDir = "/data/tdarr";
    user = "thinkcentre";
    group = "thinkcentre";
    libraryDir = ["/data/Media"];

    server = {
      webUIPort = config.my.services.tdarr.port;
      serverPort = 8266;
      serverIP = "127.0.0.1";
      serverBindIP = true;
      openFirewall = false;
      auth.enable = true;
      environmentFile = config.age.secrets."tdarr-server-env".path;
    };

    nodes.main = {
      name = "pegasus";
      type = "mapped";
      environmentFile = config.age.secrets."tdarr-node-env".path;
      workers = {
        transcodeGPU = 1;
        transcodeCPU = 1;
      };
    };
  };

  systemd.services.tdarr-node-config-main.serviceConfig.ProtectHome = "yes";

  services.nginx.virtualHosts."tdarr.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.tdarr.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    websockets = true;
    tls = nginxLib.internalDomain;
  };
}
