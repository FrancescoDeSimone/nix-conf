{
  config,
  private,
  pkgs,
  inputs,
  nginxLib,
  ...
}: let
  inherit (private.nginx) email provider;
  inherit
    (nginxLib)
    domain
    internalDomain
    defaultAppVhostConfig
    largeTransferVhostConfig
    mkVhost
    tailnetOnlyAccess
    ;

  itToolsInternalHost = "it-tools.pegasus.lan";

  figletFonts = pkgs.runCommand "figlet-fonts" {} ''
    mkdir -p $out
    cp ${
      pkgs.fetchurl {
        url = "https://unpkg.com/figlet@1.6.0/fonts/3D%20Diagonal.flf";
        sha256 = "sha256-CsZh0A4xMuCy6bny4jwolxprdbA+mmmOpsUkPjh+Lpc=";
      }
    } "$out/3D Diagonal.flf"
    cp ${
      pkgs.fetchurl {
        url = "https://unpkg.com/figlet@1.6.0/fonts/3D-ASCII.flf";
        sha256 = "sha256-ywpy1pJ7fKZbFxNCVfqkvfgXVApoPfNff70yt8lTBS4=";
      }
    } "$out/3D-ASCII.flf"
    cp ${
      pkgs.fetchurl {
        url = "https://unpkg.com/figlet@1.6.0/fonts/3x5.flf";
        sha256 = "sha256-Rtgtcb3b0AAYfsdSRdN8YO24gqmyE/gZqGRAsRYn5nY=";
      }
    } "$out/3x5.flf"
  '';

  staticVhosts = {
    "${itToolsInternalHost}" = {
      serverName = itToolsInternalHost;
      listen = [
        {
          addr = "0.0.0.0";
          port = config.my.services.it-tools.port;
        }
      ];
      root = "${pkgs.it-tools}/lib";
      extraConfig =
        defaultAppVhostConfig
        + ''
          ${tailnetOnlyAccess}
          index index.html;
          location /fonts/ { alias ${figletFonts}/; }
        '';
    };
    "paint.${domain}" = mkVhost {
      public = true;
      root = "${inputs.p5aint}";
      extraConfig =
        largeTransferVhostConfig
        + ''
          index index.html;
        '';
    };
    "it-tools.${internalDomain}" = {
      forceSSL = true;
      useACMEHost = internalDomain;
      root = "${pkgs.it-tools}/lib";
      extraConfig =
        defaultAppVhostConfig
        + ''
          ${tailnetOnlyAccess}
          index index.html;
          location /fonts/ { alias ${figletFonts}/; }
        '';
    };
  };
in {
  security.acme = {
    acceptTerms = true;
    defaults.email = email;
    certs.${domain} = {
      domain = "*." + domain;
      dnsProvider = provider;
      group = "nginx";
      dnsResolver = "1.1.1.1:53";
      dnsPropagationCheck = true;
      environmentFile = config.age.secrets.provider.path;
    };
    certs.${internalDomain} = {
      domain = "*." + internalDomain;
      dnsProvider = provider;
      group = "nginx";
      dnsResolver = "1.1.1.1:53";
      dnsPropagationCheck = true;
      environmentFile = config.age.secrets.provider.path;
    };
  };

  services = {
    prometheus.exporters.nginx = {
      enable = true;
      openFirewall = false;
      port = config.my.services.nginx.exporter;
      listenAddress = "127.0.0.1";
    };

    fail2ban = {
      enable = true;
      maxretry = 5;
      ignoreIP = [
        "10.0.0.0/8"
        "172.16.0.0/12"
        "192.168.0.0/16"
        "127.0.0.0/8"
        "100.64.0.0/10"
        "fd7a:115c:a1e0::/48"
        "::1"
      ];
      jails = {
        nginx-noscan = {
          settings = {
            enabled = true;
            filter = "nginx-botsearch";
            logpath = "/var/log/nginx/error.log";
            maxretry = 2;
            bantime = "1d";
          };
        };

        nginx-url-probe = {
          settings = {
            enabled = true;
            filter = "nginx-url-probe";
            logpath = "/var/log/nginx/access.log";
            backend = "auto";
            maxretry = 5;
            findtime = "10m";
            bantime = "1h";
          };
        };

        nginx-auth = {
          settings = {
            enabled = true;
            filter = "nginx-auth";
            logpath = "/var/log/nginx/access.log";
            maxretry = 5;
            findtime = "10m";
            bantime = "1h";
          };
        };
      };
    };

    nginx = {
      enable = true;
      additionalModules = [pkgs.nginxModules.brotli];
      recommendedGzipSettings = true;
      recommendedOptimisation = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      statusPage = true;
      logError = "/var/log/nginx/error.log warn";
      commonHttpConfig = ''
        # Rate limiting
        limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;
        limit_req_zone $binary_remote_addr zone=general:10m rate=30r/s;
        limit_req_zone $binary_remote_addr zone=login:10m rate=5r/m;
        # GPS pings are small and infrequent (per-device ~1/min)
        limit_req_zone $binary_remote_addr zone=owntracks:10m rate=30r/m;
        limit_conn_zone $binary_remote_addr zone=addr:10m;

        # Limit request size
        client_body_buffer_size 128k;

        # Tight global timeouts (overridden per-vhost where needed)
        client_body_timeout 10s;
        client_header_timeout 10s;
        send_timeout 10s;

        # Hide upstream server identity
        proxy_hide_header X-Powered-By;

        log_format vhost_combined '$remote_addr - $remote_user [$time_local] '
                                  '"$request" $status $body_bytes_sent '
                                  '"$http_referer" "$http_user_agent" '
                                  '"$host" $request_time';
        access_log /var/log/nginx/access.log vhost_combined;

        geo $tailnet_allowed {
          default 0;
          100.64.0.0/10 1;
          fd7a:115c:a1e0::/48 1;
          127.0.0.1 1;
          ::1 1;
        }

        ssl_stapling on;
        ssl_stapling_verify on;
        resolver 1.1.1.1 valid=300s;
        resolver_timeout 5s;

        limit_req_status 429;
        limit_conn_status 429;

        brotli on;
        brotli_static on;
        brotli_comp_level 6;
        brotli_types
          text/plain
          text/css
          application/javascript
          application/json
          image/svg+xml
          application/xml+rss;
      '';

      virtualHosts =
        {
          # Wildcard redirect: .pegasus.lan → ${private.nginx.internalDomain}
          "~^(?<sub>.+)\\.pegasus\\.lan$" = {
            extraConfig = ''
              access_log off;
              return 301 https://$sub.${internalDomain}$request_uri;
            '';
          };
        }
        // staticVhosts
        // {
          "_" = {
            default = true;
            rejectSSL = true;
            extraConfig = "return 444;";
          };

        };
    };
  };

  environment.etc = {
    "fail2ban/filter.d/nginx-url-probe.conf".text = ''
      [Definition]
      failregex = ^<HOST> \- \S+ \[.*?\] "\S+ \S*(/wp-admin|/phpmyadmin|/\.env|/\.git|/\.htaccess|/\.svn|/\.hg)
      ignoreregex =
    '';
    "fail2ban/filter.d/nginx-auth.conf".text = ''
      [Definition]
      failregex = ^<HOST> .*"(?:POST|GET) (?:/user/login|/api/v1/users/signin|/api/v1/auth/local|/login|/admin)(?:\?[^"]*)? HTTP/[^"]*" (?:401|403)
      ignoreregex =
    '';
  };

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [80 443 22];
  };
}
