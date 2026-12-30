{
  config,
  pkgs,
  nginxLib,
  ...
}: let
  jellyfinUpstream = "http://127.0.0.1:${toString config.my.services.jellyfin.port}";
  jellyfinVhostConfig = nginxLib.mkVhostConfig {
    csp = nginxLib.mediaAppCsp;
    extraConfig = ''
      client_max_body_size 20M;

      # Long timeout for streaming responses to slow-but-alive clients
      send_timeout 3600s;

      # Disable error interception so Jellyfin controls its own responses
      proxy_intercept_errors off;
    '';
    # No rateLimitRules: the web client floods dozens of chunk requests
    # on load and Jellyfin has its own brute-force protection.
    rules = nginxLib.hiddenPathRules + nginxLib.probeExtensionRules + nginxLib.defaultRobotsRules + nginxLib.scannerBlockRules;
  };
  jellyfinProxyConfig = nginxLib.mkStreamingProxyConfig {connectTimeout = "10s";};
in {
  my.homepage.services.jellyfin = {
    name = "Jellyfin";
    group = "Media";
    description = "Media streaming";
    icon = "mdi-play-box-multiple-outline";
    host = "jellyfin.${nginxLib.internalDomain}";
  };

  services.jellyfin = {
    enable = true;
    openFirewall = false;
    user = "thinkcentre";
    dataDir = "/data/jellyfin";
    forceEncodingConfig = true;
    hardwareAcceleration = {
      enable = true;
      type = "vaapi";
      device = "/dev/dri/renderD128";
    };
    transcoding = {
      enableToneMapping = true;
      throttleTranscoding = true;
      enableHardwareEncoding = true;
      hardwareDecodingCodecs = {
        h264 = true;
        hevc = true;
        hevc10bit = true;
        vp9 = true;
      };
      hardwareEncodingCodecs = {
        hevc = true;
      };
    };
    package = pkgs.unstable.jellyfin.override {
    jellyfin-web = pkgs.unstable.jellyfin-web.overrideAttrs (_: _: {
        installPhase = ''
          runHook preInstall
          sed -i "s#</body>#<!-- JellyClip-Ui:start -->\n<link rel=\"stylesheet\" href=\"configurationpage?name=jellyclip.css\\&v=0.2.0.0\">\n<script src=\"configurationpage?name=jellyclip.js\\&v=0.2.0.0\"></script>\n<!-- JellyClip-Ui:end -->\n</body>#" dist/index.html
          mkdir -p $out/share
          cp -a dist $out/share/jellyfin-web
          runHook postInstall
        '';
      });
    };
  };

  systemd.services.jellyfin.serviceConfig.ProtectHome = "yes";
  # ProtectHome hides ~/.aspnet; keep .NET data protection keys under dataDir.
  systemd.services.jellyfin.environment.HOME = "/data/jellyfin";

  services.nginx.virtualHosts = {
    "jellyfin.${nginxLib.domain}" = nginxLib.mkProxyVhost {
      public = true;
      upstream = jellyfinUpstream;
      vhostConfig = jellyfinVhostConfig;
      websockets = true;
      locationExtraConfig = jellyfinProxyConfig;
      http2 = false;
      extraLocations = {
        # Throttle Jellyfin login endpoints without throttling media chunks
        "~* ^/Users/Authenticate(ByName|WithQuickConnect)$" = nginxLib.mkProxyLocation {
          upstream = jellyfinUpstream;
          extraConfig = ''
            limit_req zone=login burst=10 nodelay;
            ${jellyfinProxyConfig}
          '';
        };
      };
    };
    "jellyfin.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
      upstream = "${jellyfinUpstream}/";
      vhostConfig = jellyfinVhostConfig;
      websockets = true;
      locationExtraConfig = jellyfinProxyConfig;
      tls = nginxLib.internalDomain;
      http2 = false;
    };
  };
}
