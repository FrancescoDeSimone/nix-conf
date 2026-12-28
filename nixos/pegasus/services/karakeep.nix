{
  config,
  pkgs,
  nginxLib,
  ...
}: {
  my.homepage.services.karakeep = {
    name = "Karakeep";
    group = "Daily";
    description = "Saved links and knowledge";
    icon = "mdi-bookmark-box-multiple-outline";
    host = "karakeep.${nginxLib.internalDomain}";
  };

  services.karakeep = {
    enable = true;
    package = pkgs.unstable.karakeep;
    meilisearch.enable = true;
    browser.enable = true;
    environmentFile = config.age.secrets.hoarder.path;
    extraEnvironment = {
      PORT = toString config.my.services.karakeep.port;
    };
  };

  services.nginx.virtualHosts."karakeep.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.karakeep.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    locationExtraConfig = ''
      proxy_intercept_errors off;
      proxy_buffering off;
      proxy_set_header Accept-Encoding "";
    '';
    tls = nginxLib.internalDomain;
  };
}
