{
  config,
  private,
  pkgs,
  nginxLib,
  ...
}: let
  pegasusLanIp = "192.168.188.53";
  pegasusTailIp = "100.64.0.1";
  tailDomain = "tail.${private.nginx.domain}";
  pegasusTailName = "pegasus.${tailDomain}";
  exporterPort = config.my.services.adguard.exporter;
  uiPort = config.my.services.adguard.port;
  upstreamResolvers = [
    "1.1.1.1"
    "1.0.0.1"
    "8.8.8.8"
    "8.8.4.4"
  ];
  blocklistFilters = [
    {
      name = "AdGuard DNS filter";
      url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt";
      enabled = true;
    }
    {
      name = "AdAway official hosts";
      url = "https://adaway.org/hosts.txt";
      enabled = true;
    }
    {
      name = "Pete Lowe blocklist hosts";
      url = "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=hosts&showintro=0&mimetype=plaintext";
      enabled = true;
    }
    {
      name = "StevenBlack Unified hosts";
      url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
      enabled = true;
    }
    {
      name = "gambling";
      url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/gambling/hosts";
      enabled = true;
    }
    {
      name = "porn";
      url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/porn/hosts";
      enabled = true;
    }
    {
      name = "spotify";
      url = "https://raw.githubusercontent.com/Isaaker/Spotify-AdsList/main/Lists/standard_list.txt";
      enabled = true;
    }
  ];
in {
  my.homepage.services.adguard = {
    name = "AdGuard";
    group = "Network";
    description = "DNS filtering and local resolver";
    icon = "mdi-shield-check-outline";
    host = "adguard.${nginxLib.internalDomain}";
    widget = {
      type = "adguard";
      url = "http://127.0.0.1:${toString config.my.services.adguard.port}";
      username = "admin";
      password = "{{HOMEPAGE_VAR_ADGUARD_PASS}}";
    };
  };

  services.adguardhome = {
    enable = true;
    openFirewall = false;
    # The module's preStart merges `settings` over
    # /var/lib/AdGuardHome/AdGuardHome.yaml on every start (nix values win), so
    # web-UI-only state (user_rules, blocked_services, ...) survives restarts
    # while everything declared here is enforced.
    mutableSettings = true;

    settings = {
      http.address = "127.0.0.1:${toString uiPort}";
      filters = blocklistFilters;
      dns = {
        ratelimit = 0;
        bind_hosts = [
          "127.0.0.1"
          pegasusLanIp
          pegasusTailIp
        ];
        port = 53;
        bootstrap_dns = upstreamResolvers;
        upstream_dns =
          [
            "[/${tailDomain}/]100.100.100.100"
          ]
          ++ upstreamResolvers;
      };
      filtering = {
        protection_enabled = true;
        filtering_enabled = true;

        # Resolve all VPN-only service aliases through the pegasus node.
        rewrites = [
          {
            domain = "adguard.pegasus.lan";
            answer = pegasusLanIp;
            enabled = true;
          }
          {
            domain = "pegasus.lan";
            answer = pegasusTailName;
            enabled = true;
          }
          {
            domain = "*.pegasus.lan";
            answer = pegasusTailName;
            enabled = true;
          }
          {
            domain = private.nginx.internalDomain;
            answer = pegasusTailName;
            enabled = true;
          }
          {
            domain = "*.${private.nginx.internalDomain}";
            answer = pegasusTailName;
            enabled = true;
          }
        ];
      };
      querylog.enabled = true;
      statistics.enabled = true;
      users = [
        {
          name = "admin";
          password = private.adguard.hash;
        }
      ];
    };
  };

  systemd.services.adguardhome = {
    after = ["tailscaled.service"];
    wants = ["tailscaled.service"];
  };

  systemd.services.adguard-exporter = {
    description = "AdGuard Home Prometheus Exporter";
    after = ["adguardhome.service" "network.target"];
    requires = ["adguardhome.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.adguard-exporter}/bin/adguardexporter";
      Restart = "on-failure";
      DynamicUser = true;
      WorkingDirectory = "/tmp";
      StateDirectory = "adguard-exporter";
      RuntimeDirectory = "adguard-exporter";
      EnvironmentFile = config.age.secrets."adguard-admin".path;
      Environment = [
        "ADGUARD_HOST=http://127.0.0.1:${toString config.my.services.adguard.port}"
        "EXPORTER_PORT=${toString exporterPort}"
        "SCRAPE_INTERVAL=30"
        "LOG_LEVEL=INFO"
      ];
    };
  };

  networking.firewall = {
    interfaces.tailscale0 = {
      allowedTCPPorts = [53];
      allowedUDPPorts = [53];
    };

    # eno1 is the only NIC (uplink included), so scope DNS to private source
    # networks instead of exposing it on the WAN side too. The private ranges
    # also cover Incus/Docker containers and the tailnet, and private source
    # addresses cannot arrive from the internet (see rpfilter). The admin UI
    # listens on loopback and is reached only through the tailnet nginx proxy.
    extraInputRules = ''
      ip  saddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } tcp dport 53 accept
      ip6 saddr fc00::/7 tcp dport 53 accept
      ip  saddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } udp dport 53 accept
      ip6 saddr fc00::/7 udp dport 53 accept
    '';
  };

  services.nginx.virtualHosts."adguard.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.adguard.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    websockets = true;
    tls = nginxLib.internalDomain;
  };

  services.nginx.virtualHosts."adguard-exporter.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.adguard.exporter}/metrics";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
