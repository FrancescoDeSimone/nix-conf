{
  config,
  nginxLib,
  ...
}: {
  my.homepage.services.deemix = {
    name = "Deemix";
    group = "Media";
    description = "Music downloads";
    icon = "mdi-music-box-multiple";
    host = "deemix.${nginxLib.internalDomain}";
  };

  imports = [../../../modules/nixos/deemix];

  my.services.deemix = {
    enable = true;
    dataDir = "/var/lib/deemix";
    musicDir = "/data/Media/Music";
    host = "127.0.0.1";
    singleUser = true;
    arlFile = config.age.secrets."deemix-arl".path;
  };

  services.nginx.virtualHosts."deemix.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.deemix.port}/";
    vhostConfig = nginxLib.mkVhostConfig {
      csp = null;
      rules = nginxLib.defaultAppRules;
    };
    websockets = true;
    tls = nginxLib.internalDomain;
  };
}
