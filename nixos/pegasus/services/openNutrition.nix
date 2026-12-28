{
  config,
  private,
  nginxLib,
  ...
}: {
  my.homepage.services.opennutrition = {
    name = "openNutrition";
    group = "Daily";
    description = "Nutrition, supplements and body weight";
    icon = "mdi-food-apple-outline";
    host = "opennutrition.${private.nginx.domain}";
  };

  imports = [../../../modules/nixos/openNutrition];

  my.services.openNutrition = {
    enable = true;
    trustProxy = true;
    # Public host: only the first account and invite codes can register.
    registrationOpen = false;
    integrationOrigins = "https://opengym.${private.nginx.domain}";
  };

  services.nginx.virtualHosts."opennutrition.${private.nginx.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig =
      nginxLib.mkVhostConfig {
        csp = nginxLib.defaultAppCsp;
        # No rateLimitRules: Next.js loads dozens of chunks on cold
        # start and the service worker warms them; burst=50 → 429.
        rules = nginxLib.sharedAppRules;
      }
      + ''
        # Retained meal photos are uploaded through the API.
        client_max_body_size 25M;
      '';
    locations = {
      "/" = nginxLib.mkProxyLocation {
        upstream = "http://127.0.0.1:${toString config.my.services.openNutrition.port}";
        extraConfig = ''
          proxy_intercept_errors off;
          proxy_read_timeout 300s;
          proxy_send_timeout 300s;
        '';
      };
    };
  };
}
