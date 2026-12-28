{
  config,
  private,
  pkgs,
  # lib,
  nginxLib,
  ...
}: let
  opencloudPort = config.my.services.opencloud.port;
  opencloudUpstream = "https://192.168.103.11:${toString opencloudPort}/";
  hostAddress = "192.168.103.10";
  localAddress = "192.168.103.11";
  stateDir = "/var/lib/opencloud";
  # duplicatiPort = config.my.services.duplicati.port;
  # duplicatiPasswordExists = builtins.pathExists ../../../secrets/duplicati-password.age;
  hostPkgs = pkgs;
  webApps = {
    pastebin = pkgs.fetchzip {
      url = "https://github.com/opencloud-eu/web-extensions/releases/download/pastebin-v2.1.0/pastebin-2.1.0.zip";
      hash = "sha256-0xkr1oOQoMm3yV46B8QeIqfzjOqwoorWdBPWimfIC78=";
      stripRoot = false;
    };
    unzip = pkgs.fetchzip {
      url = "https://github.com/opencloud-eu/web-extensions/releases/download/unzip-v2.1.0/unzip-2.1.0.zip";
      hash = "sha256-sDBGSJYw6wXEp1mBorDBTwHR/RJctQZYrAH1fJ4Yqxk=";
      stripRoot = false;
    };
    importer = pkgs.fetchzip {
      url = "https://github.com/opencloud-eu/web-extensions/releases/download/importer-v2.0.0/importer-2.0.0.zip";
      hash = "sha256-Jd8cPtB3ZWad1Th6tHtxuu/k67EnQVM1e7QJXp9m6Q4=";
      stripRoot = false;
    };
    "com.github.jankaritech.mdpresentation-viewer" = pkgs.fetchzip {
      url = "https://github.com/JankariTech/web-app-presentation-viewer/releases/download/3.0.0/mdpresentation-viewer-opencloud-3.0.0.zip";
      hash = "sha256-oC6WSGhbnIuPDP1qa/WV0Xp1+TQt1KBXMUMQciqD14s=";
      stripRoot = false;
    };
  };
in {
  my.homepage.services.opencloud = {
    name = "OpenCloud";
    group = "Daily";
    description = "Remote cloud workspace";
    icon = "mdi-cloud-outline";
    host = "opencloud.${private.nginx.domain}";
  };
  networking.nat = {
    enable = true;
    internalInterfaces = ["ve-opencloud"];
    externalInterface = "eno1";
    enableIPv6 = true;
  };

  # age.secrets = lib.optionalAttrs duplicatiPasswordExists {
  #   "duplicati-password" = {
  #     file = ../../../secrets/duplicati-password.age;
  #     owner = "root";
  #     group = "root";
  #     mode = "0400";
  #   };
  # };

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 root root -"
  ];

  containers.opencloud = {
    autoStart = true;
    privateNetwork = true;
    inherit hostAddress localAddress;

    bindMounts =
      {
        "/var/lib/opencloud" = {
          hostPath =
            if builtins.pathExists "/nextcloud/opencloud"
            then "/nextcloud/opencloud"
            else stateDir;
          isReadOnly = false;
        };
      }
      # // lib.optionalAttrs duplicatiPasswordExists {
      #   "/run/duplicati-password" = {
      #     hostPath = config.age.secrets."duplicati-password".path;
      #     isReadOnly = true;
      #   };
      # }
      // {
        # Nextcloud archive: stays mounted read-only until every value has
        # been migrated to OpenCloud and Phonetrack history exported.
        "/nextcloud" = {
          hostPath = "/nextcloud";
          isReadOnly = true;
        };
      };

    config = {
      config,
      lib,
      pkgs,
      ...
    }: let
      cfg = config.services.opencloud;
      usesGeneratedConfig = (cfg.settings.opencloud or {}) == {};
      adminPasswordFile = "${cfg.stateDir}/bootstrap-admin-password";
    in {
      networking.hosts = {
        # Hairpin the canonical URL through host nginx (443), so OIDC
        # discovery, token verification and companion self-calls inside the
        # container work even without public DNS reachability.
        "${hostAddress}" = ["opencloud.${private.nginx.domain}"];
      };

      services.opencloud = {
        enable = true;
        package = hostPkgs.opencloud;
        address = "0.0.0.0";
        port = opencloudPort;
        # Canonical public URL: config.json, the OIDC issuer and web client
        # calls all follow it. The internal vhost stays reachable, but it is
        # no longer the identity the instance presents to itself.
        url = "https://opencloud.${private.nginx.domain}";
      };

      systemd.services.opencloud-init-config = lib.mkIf (cfg.enable && usesGeneratedConfig) {
        serviceConfig.ReadWritePaths = lib.mkForce [
          "/etc/opencloud"
          cfg.stateDir
        ];

        script = lib.mkForce ''
          set -eux
          config="''${OC_CONFIG_DIR}/opencloud.yaml"

          if [ ! -e "$config" ]; then
            if [ ! -e "${adminPasswordFile}" ]; then
              umask 0077
              ${pkgs.openssl}/bin/openssl rand -hex 16 > "${adminPasswordFile}"
              chown root:root "${adminPasswordFile}"
              chmod 0400 "${adminPasswordFile}"
            fi

            echo "Provisioning initial OpenCloud config..."
            opencloud init \
              --insecure "''${OC_INSECURE:-false}" \
              --admin-password "$(< "${adminPasswordFile}")" \
              --config-path "''${OC_CONFIG_DIR}"
            chown ${cfg.user}:${cfg.group} "$config"
          fi
        '';
      };

      # services.duplicati =
      #   {
      #     enable = true;
      #     interface = "any";
      #     user = "root";
      #     port = duplicatiPort;
      #     parameters = ''
      #       --webservice-allowedhostnames=duplicati.${private.nginx.internalDomain}
      #     '';
      #   }
      #   // lib.optionalAttrs duplicatiPasswordExists {
      #     serverPasswordFile = "/run/duplicati-password";
      #   };
      #
      # systemd.services.duplicati = {
      #   preStart = "chmod 700 /var/lib/duplicati";
      #   serviceConfig.StateDirectoryMode = "0700";
      # };

      networking.firewall = {
        enable = true;
        allowedTCPPorts = [opencloudPort 3020];
      };

      users.users.uppy-companion = {
        isSystemUser = true;
        group = "uppy-companion";
        home = "/var/lib/uppy-companion";
        createHome = true;
      };

      users.groups.uppy-companion = {};

      # Companion backend for the importer web app, same origin as
      # OpenCloud so no extra CSP rules are needed.
      systemd.services.uppy-companion = {
        description = "Uppy Companion";
        after = ["network.target"];
        wantedBy = ["multi-user.target"];
        environment = {
          COMPANION_PORT = "3020";
          COMPANION_DOMAIN = "opencloud.${private.nginx.domain}";
          COMPANION_PROTOCOL = "https";
          COMPANION_PATH = "/companion";
          COMPANION_DATADIR = "/var/lib/uppy-companion/data";
          COMPANION_SELF_ENDPOINT = "https://opencloud.${private.nginx.domain}/companion";
          COMPANION_CLIENT_ORIGINS = "https://opencloud.${private.nginx.domain}";
          COMPANION_ENABLE_URL_ENDPOINT = "true";
        };
        serviceConfig = {
          ExecStartPre = pkgs.writeShellScript "uppy-companion-secret" ''
            set -euo pipefail
            mkdir -p /var/lib/uppy-companion /var/lib/uppy-companion/data
            if [[ ! -f /var/lib/uppy-companion/secret ]]; then
              ${pkgs.openssl}/bin/openssl rand -hex 32 > /var/lib/uppy-companion/secret
              chmod 600 /var/lib/uppy-companion/secret
            fi
            chown -R uppy-companion:uppy-companion /var/lib/uppy-companion
          '';
          ExecStart = pkgs.writeShellScript "uppy-companion-start" ''
            set -euo pipefail
            secret="$(tr -d '\r\n' < /var/lib/uppy-companion/secret)"
            export COMPANION_SECRET="$secret"
            export COMPANION_PREAUTH_SECRET="$secret"
            exec "${pkgs.uppy-companion}/bin/companion"
          '';
          User = "uppy-companion";
          Group = "uppy-companion";
          Restart = "always";
          RestartSec = 5;
          StateDirectory = "uppy-companion";
          StateDirectoryMode = "0750";
          ReadWritePaths = ["/var/lib/uppy-companion"];
          UMask = "0007";
        };
      };

      # Point the importer web app at the local Companion instance (canonical
      # public URL so it also works off-tailnet).
      environment.etc."opencloud/apps.yaml".text = ''
        importer:
          config:
            companionUrl: 'https://opencloud.${private.nginx.domain}/companion'
      '';

      # Seed declarative web apps (pastebin, unzip, ...) from the
      # nix store on every boot so version bumps apply cleanly.
      systemd.services.opencloud-web-apps = {
        description = "Install declarative OpenCloud web apps";
        before = ["opencloud.service"];
        wantedBy = ["multi-user.target"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          set -euo pipefail
          appsDir="${cfg.stateDir}/web/assets/apps"
          mkdir -p "$appsDir"
          ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: src: ''
              rm -rf "$appsDir/${name}"
              cp -r "${src}/${name}" "$appsDir/${name}"
            '')
            webApps)}
          chown -R ${cfg.user}:${cfg.group} "$appsDir"
        '';
      };

      networking.resolvconf.enable = false;
      environment.etc."resolv.conf".text = "nameserver 8.8.8.8";

      system.stateVersion = "25.11";
    };
  };

  services.nginx.virtualHosts."opencloud.${nginxLib.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig = nginxLib.mkVhostConfig {
      extraConfig =
        nginxLib.largeTransferTimeouts
        + ''
          client_max_body_size 10G;
          proxy_request_buffering off;
        '';
      rules =
        nginxLib.hiddenPathRules
        + nginxLib.scannerBlockRules
        + nginxLib.cloudRobotsRules
        + nginxLib.rateLimitRules;
    };
    locations = {
      # The container presents a self-signed cert; nginx is the only
      # HTTP client that reaches it.
      "/" = nginxLib.mkProxyLocation {
        upstream = opencloudUpstream;
        websockets = true;
        extraConfig = ''
          proxy_ssl_verify off;
          proxy_ssl_server_name on;
        '';
      };
      # Importer companion (uppy): tailnet-only to prevent public SSRF.
      "= /companion" = {return = "404";};
      "= /companion/" = {return = "404";};
      "/companion/" = nginxLib.mkProxyLocation {
        upstream = "http://192.168.103.11:3020/companion/";
        websockets = true;
        extraConfig = nginxLib.tailnetOnlyAccess;
      };
    };
  };

  # services.nginx.virtualHosts."duplicati.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
  #   upstream = "http://192.168.103.11:${toString duplicatiPort}/";
  #   vhostConfig = nginxLib.defaultAppVhostConfig;
  #   websockets = true;
  #   tls = nginxLib.internalDomain;
  # };
}
