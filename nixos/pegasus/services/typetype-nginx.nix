{
  config,
  private,
  pkgs,
  nginxLib,
  ...
}: {
  # TypeType: the frontend dist is static (extracted from the pinned
  # image), so this vhost has an explicit root; the proxy routes
  # mirror the upstream web image's nginx.conf.
  services.nginx.virtualHosts."typetype.${private.nginx.domain}" = nginxLib.mkVhost {
    public = true;
    root = "${pkgs.typetype-web}/html";
    extraConfig = nginxLib.mkVhostConfig {
      csp = nginxLib.mediaAppCsp;
      extraConfig =
        nginxLib.largeTransferTimeouts
        + ''
          client_max_body_size 2g;

          gzip on;
          gzip_static on;
          gzip_vary on;
          gzip_types text/plain text/css application/javascript application/json image/svg+xml;

          # The API owns its responses (SPA fallback + JSON errors),
          # so no proxy error interception.
          proxy_intercept_errors off;
        '';
      # No rateLimitRules: playback and downloads flood requests like
      # jellyfin (same rationale as jellyfinVhostConfig).
      rules = nginxLib.hiddenPathRules + nginxLib.probeExtensionRules + nginxLib.defaultRobotsRules + nginxLib.scannerBlockRules;
    };
    locations = let
      serverUpstream = "http://192.168.106.11:${toString config.my.services.typetype.port}";
      downloaderUpstream = "http://192.168.106.11:18093";
      versionNoCache = ''
        ${nginxLib.tailnetOnlyAccess}
        default_type application/json;
        expires -1;
      '';
      streamingProxy = ''
        client_max_body_size 2g;
        proxy_buffering off;
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
      '';
      bilibiliProxy = ''
        rewrite ^/api/bilibili/(.*)$ /$1 break;
        proxy_ssl_server_name on;
        proxy_set_header Host api.bilibili.com;
        proxy_set_header Referer "https://space.bilibili.com/";
        proxy_set_header User-Agent "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";
        proxy_set_header Authorization "";
        proxy_set_header Cookie "";
        proxy_read_timeout 30s;
        proxy_send_timeout 30s;
      '';
    in {
      "= /api/version" = {
        alias = "${pkgs.typetype-web}/html/version.json";
        extraConfig = versionNoCache;
      };
      "= /api/version/web" = {
        alias = "${pkgs.typetype-web}/html/version-web.json";
        extraConfig = versionNoCache;
      };
      "= /api/version/server" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/version";
        extraConfig = versionNoCache;
      };
      "= /api/version/token" = nginxLib.mkProxyLocation {
        upstream = "http://192.168.106.11:8081/version";
        extraConfig = versionNoCache;
      };
      "= /api/version/downloader" = nginxLib.mkProxyLocation {
        upstream = downloaderUpstream + "/version";
        extraConfig = versionNoCache;
      };

      "= /api/rss/feeds" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/rss/feeds";
        extraConfig = streamingProxy;
      };
      "^~ /api/rss/feeds/" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/rss/feeds/";
        extraConfig = streamingProxy;
      };

      # The five bilibili endpoints the web client fetches directly
      # (upstream proxies them with fixed headers + GET only).
      # recommendedProxySettings would re-set Host=$host AFTER our
      # own header, so it is off here.
      "= /api/bilibili/x/polymer/web-space/seasons_series_list" = {
        proxyPass = "https://api.bilibili.com";
        recommendedProxySettings = false;
        extraConfig = bilibiliProxy + ''limit_except GET { deny all; }'';
      };
      "= /api/bilibili/x/polymer/web-space/seasons_archives_list" = {
        proxyPass = "https://api.bilibili.com";
        recommendedProxySettings = false;
        extraConfig = bilibiliProxy + ''limit_except GET { deny all; }'';
      };
      "= /api/bilibili/x/series/archives" = {
        proxyPass = "https://api.bilibili.com";
        recommendedProxySettings = false;
        extraConfig = bilibiliProxy + ''limit_except GET { deny all; }'';
      };
      "= /api/bilibili/x/series/recArchivesByKeywords" = {
        proxyPass = "https://api.bilibili.com";
        recommendedProxySettings = false;
        extraConfig = bilibiliProxy + ''limit_except GET { deny all; }'';
      };
      "= /api/bilibili/x/web-interface/card" = {
        proxyPass = "https://api.bilibili.com";
        recommendedProxySettings = false;
        extraConfig = bilibiliProxy + ''limit_except GET { deny all; }'';
      };

      # Generic API: strip /api and serve straight from the JVM.
      "^~ /api/" = nginxLib.mkProxyLocation {
        upstream = serverUpstream;
        websockets = true;
        extraConfig = ''
          rewrite ^/api/(.*)$ /$1 break;
          client_max_body_size 2g;
          proxy_buffering off;
          proxy_read_timeout 300s;
          proxy_send_timeout 300s;
        '';
      };

      # Prefix-preserving playback paths (upstream routes; SABR and
      # media proxies keep their path prefix).
      "^~ /sabr/" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/sabr/";
        websockets = true;
        extraConfig = streamingProxy;
      };
      "^~ /streams/" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/streams/";
        extraConfig = streamingProxy;
      };
      "= /proxy" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/proxy";
        extraConfig = streamingProxy;
      };
      "^~ /proxy/" = nginxLib.mkProxyLocation {
        upstream = serverUpstream + "/proxy/";
        extraConfig = streamingProxy;
      };

      # The SPA itself.
      "/" = {
        tryFiles = "$uri $uri/ /index.html";
      };
      "~* \\.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2)$" = {
        extraConfig = ''
          expires 1y;
          add_header Cache-Control "public, immutable";
          ${nginxLib.baseSecurityHeaders}
          # Nested add_header kills parent headers, including this CSP.
          add_header Content-Security-Policy "${nginxLib.mediaAppCsp}" always;
        '';
      };
    };
  };
}
