{
  config,
  private,
  nginxLib,
  ...
}: {
  my.homepage.services.opengym = {
    name = "openGym";
    group = "Daily";
    description = "Gym and body-weight tracking";
    icon = "mdi-dumbbell";
    host = "opengym.${private.nginx.domain}";
  };

  imports = [../../../modules/nixos/opengym];

  my.services.opengym = {
    enable = true;
    trustProxy = true;
    firstUserAdmin = true;
    passwordLogin = true;
    inviteOnly = true;
    allowGuest = false;
    adminUids = "RcpaXF01DsbfJSni";
  };

  services.nginx.virtualHosts."opengym.${private.nginx.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig =
      nginxLib.mkVhostConfig {
        csp = nginxLib.defaultAppCsp;
        # No rateLimitRules: the PWA loads ~40 chunks on cold start and the
        # service worker precaches them, so burst=50 returns 429 and boot
        # dies with "Could not load /assets/index-*.js".
        rules = nginxLib.sharedAppRules;
      }
      + ''
        # Progress photos are uploaded through /api.
        client_max_body_size 25M;
      '';
    root = "${config.my.services.opengym.frontendPackage}/share/opengym";
    locations = {
      "/" = {
        tryFiles = "$uri $uri/ /index.html";
      };
      "^~ /api/" = nginxLib.mkProxyLocation {
        upstream = "http://127.0.0.1:${toString config.my.services.opengym.port}";
        extraConfig = ''
          proxy_intercept_errors off;
          proxy_read_timeout 300s;
          proxy_send_timeout 300s;
        '';
      };
      # Exercise stills/animations: immutable per build, licensed for
      # openGym only (catalogue/media/NOTICE.md) — CORP keeps other
      # sites from embedding them. A location-level add_header drops
      # the server-level ones, so they are re-declared in full here
      # (the nginx.conf builder's gixy check enforces the complete
      # set); caching comes from `expires`, not add_header.
      "^~ /exercise-media/" = {
        extraConfig = ''
          expires 30d;
          ${nginxLib.baseSecurityHeaders}
          add_header Content-Security-Policy "${nginxLib.defaultAppCsp}" always;
          add_header Cross-Origin-Resource-Policy "same-origin" always;
        '';
      };
    };
  };
}
