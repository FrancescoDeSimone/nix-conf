{
  config,
  nginxLib,
  ...
}: let
  seerrUpstream = "http://127.0.0.1:${toString config.my.services.seerr.port}";
  seerrLocations = {
    # Throttle Jellyseerr local login endpoint
    "= /api/v1/auth/local" = nginxLib.mkProxyLocation {
      upstream = seerrUpstream;
      extraConfig = "limit_req zone=login burst=10 nodelay;";
    };
    "/" = nginxLib.mkProxyLocation {upstream = seerrUpstream;};
  };
in {
  my.homepage.services.seerr = {
    name = "Seerr";
    group = "Media";
    description = "Media requests";
    icon = "mdi-movie-search-outline";
    host = "seerr.${nginxLib.internalDomain}";
  };

  services.seerr = {
    enable = true;
    port = config.my.services.seerr.port;
    openFirewall = false;
  };
  services.nginx.virtualHosts."seerr.${nginxLib.internalDomain}" = nginxLib.mkVhost {
    accessPolicy = nginxLib.tailnetOnlyAccess;
    extraConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
    locations = seerrLocations;
  };
}
