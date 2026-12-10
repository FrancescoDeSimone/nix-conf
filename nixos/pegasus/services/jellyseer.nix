{
  config,
  nginxLib,
  ...
}: {
  services.seerr = {
    enable = true;
    port = config.my.services.seerr.port;
    openFirewall = false;
  };

  services.nginx.virtualHosts."seerr.${nginxLib.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig = nginxLib.largeTransferVhostConfig;
    locations = let
      seerrUpstream = "http://127.0.0.1:${toString config.my.services.seerr.port}";
    in {
      # Throttle Jellyseerr local login endpoint
      "= /api/v1/auth/local" = nginxLib.mkProxyLocation {
        upstream = seerrUpstream;
        extraConfig = "limit_req zone=login burst=10 nodelay;";
      };
      "/" = nginxLib.mkProxyLocation {upstream = seerrUpstream;};
    };
  };
}
