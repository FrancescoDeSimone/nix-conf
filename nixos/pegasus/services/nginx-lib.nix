# Shared nginx building blocks for the pegasus vhosts.
#
# The global nginx module keeps server-wide concerns (ACME, rate-limit zones,
# logging, fail2ban). Service modules own their own virtualHosts and pull the
# reusable pieces from here through the `nginxLib` module argument.
{
  config,
  lib,
  pkgs,
  private,
  ...
}: let
  inherit (private.nginx) domain internalDomain;

  defaultAppCsp = "default-src 'self' http: https: data: blob: 'unsafe-inline' 'unsafe-eval';";
  mediaAppCsp = "default-src 'self' http: https: data: blob: 'unsafe-inline';";

  baseSecurityHeaders = ''
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Permissions-Policy "camera=(), microphone=(), geolocation=(), payment=()" always;
    server_tokens off;
  '';

  largeTransferTimeouts = ''
    # Relaxed timeouts for services handling uploads/downloads
    client_body_timeout 30s;
    client_header_timeout 30s;
    send_timeout 60s;
  '';

  customErrorPage = pkgs.writeTextDir "share/nginx/html/404.html" ''
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <title>404 - Service Not Found</title>
        <style>
            body {
                background-color: #1e1e2e; color: #cdd6f4; font-family: monospace;
                display: flex; flex-direction: column; align-items: center;
                justify-content: center; height: 100vh; margin: 0;
            }
            h1 { font-size: 6rem; margin: 0; color: #f38ba8; }
            p { font-size: 1.5rem; margin-top: 10px; }
            a { color: #89b4fa; text-decoration: none; margin-top: 20px; border-bottom: 2px solid #89b4fa; }
        </style>
    </head>
    <body>
        <h1>404</h1>
        <p>This service does not exist on Pegasus.</p>
        <a href="https://homepage.${internalDomain}">Return to Dashboard</a>
    </body>
    </html>
  '';

  errorPageRules = ''
    # Custom error page
    error_page 404 /404.html;
    proxy_intercept_errors on;
    location = /404.html {
      root ${customErrorPage}/share/nginx/html;
      internal;
    }
  '';

  hiddenPathRules = ''
    # Block all hidden files and directories (dotfiles),
    # except RFC 5785 service metadata (OIDC discovery etc.)
    # and OpenCloud app data (pastebin etc. live under .space/).
    location ~ /\.(?!well-known($|/)|space($|/)) {
      deny all;
      log_not_found off;
    }
  '';

  probeExtensionRules = ''
    # Block dangerous/probing file extensions
    location ~* \.(git|log|sql|env|yml|yaml|bak|php|asp|aspx|jsp|cgi|sh|py|pl|conf)$ {
      deny all;
    }
  '';

  defaultRobotsRules = ''
    # Crawl prevention
    location = /robots.txt {
      return 200 "User-agent: *\nDisallow: /admin\nDisallow: /config\nDisallow: /\n";
    }
  '';

  scannerBlockRules = ''
    # Block scanners and aggressive User-Agents
    if ($http_user_agent ~* (nmap|nikto|sqlmap|dirbuster|masscan|zgrab)) {
      return 403;
    }
  '';

  cloudRobotsRules = ''
    # Crawl prevention
    location = /robots.txt {
      return 200 "User-agent: *\nDisallow: /\n";
    }
  '';

  rateLimitRules = ''
    # Rate and connection limits
    limit_req zone=general burst=50 nodelay;
    limit_conn addr 20;
  '';

  mkVhostConfig = {
    csp ? null,
    extraConfig ? "",
    rules ? "",
  }:
    baseSecurityHeaders
    + lib.optionalString (csp != null) ''
      add_header Content-Security-Policy "${csp}" always;
    ''
    + extraConfig
    + rules;

  sharedAppRules =
    errorPageRules + hiddenPathRules + probeExtensionRules + defaultRobotsRules + scannerBlockRules;

  defaultAppRules = sharedAppRules + rateLimitRules;

  defaultAppVhostConfig = mkVhostConfig {
    csp = defaultAppCsp;
    rules = defaultAppRules;
  };

  largeTransferVhostConfig = mkVhostConfig {
    csp = defaultAppCsp;
    extraConfig = largeTransferTimeouts;
    rules = defaultAppRules;
  };

  publicVhostAttrs = {
    forceSSL = true;
    useACMEHost = domain;
  };

  mkVhost = {
    public ? false,
    extraConfig,
    accessPolicy ? null,
    root ? null,
    locations ? null,
    tls ? null,
    http2 ? null,
  }:
    (
      if public
      then publicVhostAttrs
      else {}
    )
    // (
      if tls != null
      then {
        forceSSL = true;
        useACMEHost = tls;
      }
      else {}
    )
    // {
      extraConfig = extraConfig + lib.optionalString (accessPolicy != null) accessPolicy;
    }
    // lib.optionalAttrs (root != null) {inherit root;}
    // lib.optionalAttrs (locations != null) {inherit locations;}
    // lib.optionalAttrs (http2 != null) {inherit http2;};

  mkProxyLocation = {
    upstream,
    websockets ? false,
    extraConfig ? null,
  }:
    {
      proxyPass = upstream;
    }
    // lib.optionalAttrs websockets {proxyWebsockets = true;}
    // lib.optionalAttrs (extraConfig != null) {inherit extraConfig;};

  mkProxyVhost = {
    public ? false,
    upstream,
    vhostConfig,
    accessPolicy ? null,
    websockets ? false,
    locationExtraConfig ? null,
    extraLocations ? {},
    tls ? null,
    http2 ? null,
  }:
    mkVhost {
      inherit public accessPolicy tls http2;
      extraConfig = vhostConfig;
      locations =
        {
          "/" = mkProxyLocation {
            inherit upstream websockets;
            extraConfig = locationExtraConfig;
          };
        }
        // extraLocations;
    };

  mkStreamingProxyConfig = {connectTimeout ? null}:
    ''
      # Streaming-friendly proxy settings
      proxy_buffering off;
      proxy_request_buffering off;
      proxy_read_timeout 3600s;
      proxy_send_timeout 3600s;
    ''
    + lib.optionalString (connectTimeout != null) ''
      proxy_connect_timeout ${connectTimeout};
    '';

  tailnetOnlyAccess = ''
    allow 100.64.0.0/10;
    allow fd7a:115c:a1e0::/48;
    allow 127.0.0.1;
    allow ::1;
    deny all;
  '';

  mkTailnetProxyVhost = args:
    mkProxyVhost (
      {
        accessPolicy = tailnetOnlyAccess;
        extraLocations = {};
      }
      // args
    );

  mkSimpleProxyVhosts = vhostConfig: hosts:
    builtins.listToAttrs (
      map
      (
        {
          name,
          public ? false,
          upstream,
          accessPolicy ? null,
          tls ? null,
        }:
          lib.nameValuePair name (mkProxyVhost {
            inherit
              public
              upstream
              vhostConfig
              accessPolicy
              tls
              ;
          })
      )
      hosts
    );

  anubisAssetLocation = anubisUpstream:
    mkProxyLocation {
      upstream = anubisUpstream;
    };

  mkAnubisUiLocations = {
    anubisUpstream,
    appUpstream ? anubisUpstream,
    rootExtraConfig ? null,
  }: {
    "^~ /.within.website/" = anubisAssetLocation anubisUpstream;
    "/" = mkProxyLocation {
      upstream = appUpstream;
      extraConfig = rootExtraConfig;
    };
  };
in {
  _module.args.nginxLib = {
    inherit
      domain
      internalDomain
      defaultAppCsp
      mediaAppCsp
      baseSecurityHeaders
      largeTransferTimeouts
      errorPageRules
      hiddenPathRules
      probeExtensionRules
      defaultRobotsRules
      scannerBlockRules
      cloudRobotsRules
      rateLimitRules
      sharedAppRules
      defaultAppRules
      defaultAppVhostConfig
      largeTransferVhostConfig
      mkVhostConfig
      mkVhost
      mkProxyLocation
      mkProxyVhost
      mkStreamingProxyConfig
      mkTailnetProxyVhost
      mkSimpleProxyVhosts
      mkAnubisUiLocations
      tailnetOnlyAccess
      ;
  };
}
