{
  config,
  nginxLib,
  ...
}: let
  gitUiAnubisUpstream = "http://unix:${config.services.anubis.instances."git-ui".settings.BIND}";
  gitUpstream = "http://192.168.200.11:${toString config.my.services.git.port}";
in {
  my.homepage.services.git = {
    name = "Git";
    group = "Daily";
    description = "Self-hosted Git service";
    icon = "mdi-source-repository";
    host = "git.${nginxLib.internalDomain}";
  };

  catppuccin.gitea = {
    enable = true;
    flavor = "mocha";
  };

  networking.nat = {
    enable = true;
    internalInterfaces = ["ve-git"];
    externalInterface = "eno1";
    enableIPv6 = true;
  };

  # services.gitea-actions-runner = {
  #   package = pkgs.gitea-actions-runner;
  #   instances."pegasus-runner" = {
  #     enable = true;
  #     url = "http://192.168.200.10:3001";
  #     name = "pegasus-runner";
  #     labels = ["linux" "x64"];
  #     # TODO: add agenix secret for token
  #   };
  # };

  containers.git = {
    autoStart = true;
    privateNetwork = true;
    hostAddress = "192.168.200.10";
    localAddress = "192.168.200.11";
    forwardPorts = [
      {
        protocol = "tcp";
        hostPort = config.my.services.git.port;
        containerPort = config.my.services.git.port;
      }
    ];

    bindMounts."/var/lib/gitea/repositories" = {
      hostPath = "/data/git/gitea/repositories";
      isReadOnly = false;
    };

    config = {pkgs, ...}: {
      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_15;
        ensureDatabases = ["gitea"];
        authentication = pkgs.lib.mkOverride 10 ''
          #type database  DBuser  auth-method
          local all       all     trust
          host all        all  127.0.0.1/32   trust
        '';
        ensureUsers = [
          {
            name = "gitea";
            ensureDBOwnership = true;
          }
        ];
      };

      services.gitea = {
        enable = true;
        database = {type = "postgres";};
        settings = {
          indexer = {
            REPO_INDEXER_ENABLED = true;
            REPO_INDEXER_PATH = "indexers/repos.bleve";
            REPO_INDEXER_EXCLUDE = "resources/bin/**";
          };
          migrations = {
            ALLOWED_DOMAINS = "github.com,api.github.com,gitlab.com,codeberg.org,git.sr.ht,bitbucket.org,api.bitbucket.org";
            ALLOW_LOCALNETWORKS = false;
            SKIP_TLS_VERIFY = false;
          };
          webhook = {
            ALLOWED_HOST_LIST = "github.com,gitlab.com,codeberg.org,git.sr.ht,bitbucket.org";
          };
          service.DISABLE_REGISTRATION = true;
          session.COOKIE_SECURE = true;
          server = {
            HTTP_ADDR = "0.0.0.0";
            HTTP_PORT = 3001;
            ROOT_URL = "https://git.${nginxLib.domain}/";
          };
        };
      };

      systemd.services."gitea" = {
        requires = ["postgresql.service"];
        after = ["postgresql.service"];
      };

      system.stateVersion = "24.11";

      networking.firewall = {
        enable = true;
        allowedTCPPorts = [3001];
      };

      networking.resolvconf.enable = false;
      environment.etc."resolv.conf".text = "nameserver 8.8.8.8";
    };
  };

  services.nginx.virtualHosts."git.${nginxLib.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig = nginxLib.largeTransferVhostConfig;
    locations = {
      # Keep Git smart HTTP, LFS and API traffic unchallenged so CLI clients keep working.
      "^~ /.within.website/" = nginxLib.mkProxyLocation {upstream = gitUiAnubisUpstream;};
      "^~ /.well-known/" = nginxLib.mkProxyLocation {upstream = gitUpstream;};
      "= /api/v1/version" = {return = "404";};
      "^~ /api/" = nginxLib.mkProxyLocation {upstream = gitUpstream;};
      "^~ /v2/" = nginxLib.mkProxyLocation {upstream = gitUpstream;};
      # Login endpoints: throttle credential stuffing (exact match beats ^~ /api/ and /)
      "= /api/v1/users/signin" = nginxLib.mkProxyLocation {
        upstream = gitUpstream;
        extraConfig = "limit_req zone=login burst=10 nodelay;";
      };
      "= /user/login" = nginxLib.mkProxyLocation {
        upstream = gitUiAnubisUpstream;
        extraConfig = "limit_req zone=login burst=10 nodelay;";
      };
      "~ \\.git/(info/refs|git-upload-pack|git-receive-pack)$" = nginxLib.mkProxyLocation {
        upstream = gitUpstream;
      };
      "~ \\.git/info/lfs/" = nginxLib.mkProxyLocation {upstream = gitUpstream;};
      "/" = nginxLib.mkProxyLocation {upstream = gitUiAnubisUpstream;};
    };
  };

  services.nginx.virtualHosts."git.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://192.168.200.11:${toString config.my.services.git.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
