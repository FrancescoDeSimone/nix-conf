{
  config,
  lib,
  pkgs,
  private,
  ...
}: let
  inherit (private.nginx) domain provider;

  certName = "ghostiny.${domain}";
  appHost = "app.ghostiny.${domain}";
  dbHost = "db.ghostiny.${domain}";

  stateDir = "/var/lib/nimbo";
  stateImage = "/data/nimbo.img";
  repoDir = "${stateDir}/repo";
  secretsDir = "${stateDir}/config/secrets";
  googleClientId = "676340958842-5uf2vh3egt22ojelbb7ak12fogqaem8b.apps.googleusercontent.com";

  authPort = 8081;
  domainPort = 8080;

  containerHostAddress = "192.168.108.10";
  containerLocalAddress = "192.168.108.11";
in {
  networking.nat = {
    enable = true;
    internalInterfaces = ["ve-nimbo"];
    externalInterface = "eno1";
    enableIPv6 = true;
  };

  # The container reaches the internet through NAT, but must not reach the LAN,
  # other containers or the tailnet. Forwarded packets from its interface are
  # dropped for private destinations ahead of the firewall filter chain. Host to
  # container traffic uses input/output, so nginx still proxies in.
  networking.nftables.tables.nimbo-isolation = {
    family = "inet";
    content = ''
      chain forward {
        type filter hook forward priority -150; policy accept;
        iifname "ve-nimbo" ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10, 169.254.0.0/16 } drop
      }
    '';
  };

  security.acme.certs.${certName} = {
    domain = "*.ghostiny.${domain}";
    dnsProvider = provider;
    dnsResolver = "1.1.1.1:53";
    dnsAuthoritativePropagationCheck = true;
    dnsRecursivePropagationCheck = true;
    environmentFile = config.age.secrets.provider.path;
    group = "nginx";
  };

  services.nginx.defaultListen = [
    {
      addr = "0.0.0.0";
      port = 80;
      ssl = false;
    }
    {
      addr = "[::]";
      port = 80;
      ssl = false;
    }
    {
      addr = "127.0.0.1";
      port = 8443;
      ssl = true;
    }
  ];

  services.nginx.virtualHosts.${appHost} = {
    forceSSL = true;
    useACMEHost = certName;

    locations = let
      apiLocation = upstream: {
        proxyPass = "http://${containerLocalAddress}:${toString upstream}";
        extraConfig = ''
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          client_max_body_size 25m;
          client_body_timeout 60s;
        '';
      };
    in {
      "^~ /v1/auth/" = apiLocation authPort;
      "= /.well-known/jwks.json" = apiLocation authPort;
      "^~ /v1/" = apiLocation domainPort;
      "= /health" = apiLocation domainPort;

      "^~ /auth/assets/" = {
        alias = "${repoDir}/deploy/compose/email-pages/";
      };
      "^~ /auth/email/" = {
        root = "${repoDir}/deploy/compose/email-pages";
        tryFiles = "/index.html =404";
      };
      "^~ /auth/password/" = {
        root = "${repoDir}/deploy/compose/email-pages";
        tryFiles = "/index.html =404";
      };
      "^~ /auth/account/" = {
        root = "${repoDir}/deploy/compose/email-pages";
        tryFiles = "/index.html =404";
      };
      "^~ /.well-known/" = {
        root = "${repoDir}/deploy/compose/public";
      };
      "/" = {return = "404";};
    };

    extraConfig = ''
      add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
      add_header X-Content-Type-Options "nosniff" always;
      add_header X-Frame-Options "SAMEORIGIN" always;
      add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    '';
  };

  services.nginx.streamConfig = ''
    map $ssl_preread_server_name $nimbo_backend {
      ${dbHost} 127.0.0.1:15432;
      default 127.0.0.1:8443;
    }

    server {
      listen 443;
      listen [::]:443;
      ssl_preread on;
      proxy_pass $nimbo_backend;
    }

    server {
      listen 127.0.0.1:15432 ssl;
      ssl_alpn postgresql;
      proxy_pass ${containerLocalAddress}:5432;
      ssl_certificate ${config.security.acme.certs.${certName}.directory}/fullchain.pem;
      ssl_certificate_key ${config.security.acme.certs.${certName}.directory}/key.pem;
      ssl_protocols TLSv1.2 TLSv1.3;
      proxy_connect_timeout 5s;
      proxy_timeout 1h;
    }
  '';

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0755 root root -"
  ];

  systemd.services.nimbo-storage = {
    description = "15 GiB storage image for the Nimbo compose stack";
    wantedBy = ["multi-user.target"];
    requiredBy = ["container@nimbo.service"];
    before = ["container@nimbo.service"];
    path = [pkgs.coreutils pkgs.e2fsprogs pkgs.util-linux];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -eu
      if [ ! -e ${stateImage} ]; then
        truncate -s 15G ${stateImage}
      fi
      if ! blkid ${stateImage} >/dev/null 2>&1; then
        mkfs.ext4 -q -F ${stateImage}
      fi
      if ! mountpoint -q ${stateDir}; then
        mount -o loop,noatime ${stateImage} ${stateDir}
      fi
      mkdir -p ${stateDir}/docker ${repoDir} ${secretsDir}
      # No deploy key any more: the operator pulls and deploys from inside the
      # container with his own credentials, so drop the leftover private copy.
      rm -rf ${stateDir}/ssh
    '';
  };

  containers.nimbo = {
    autoStart = true;
    privateNetwork = true;
    # Grants CAP_NET_ADMIN and /dev/net/tun for tailscaled.
    enableTun = true;
    hostAddress = containerHostAddress;
    localAddress = containerLocalAddress;

    additionalCapabilities = [
      "CAP_SYS_ADMIN"
      "CAP_NET_ADMIN"
      "CAP_MKNOD"
      "CAP_BPF"
      "CAP_PERFMON"
    ];
    extraFlags = [
      "--system-call-filter=@keyring"
      "--system-call-filter=@bpf"
      "--system-call-filter=@mount"
      "--system-call-filter=@system-service"
    ];

    bindMounts = {
      "${stateDir}" = {
        hostPath = stateDir;
        isReadOnly = false;
      };
      "/run/agenix/nimbo-smtp" = {
        hostPath = config.age.secrets."nimbo-smtp".path;
        isReadOnly = true;
      };
    };

    config = {pkgs, ...}: let
      compose = "${pkgs.docker-compose}/bin/docker-compose --project-directory ${repoDir} --env-file /etc/nimbo/.env -f ${repoDir}/compose.yaml -f /etc/nimbo/compose.override.yaml";
    in {
      system.stateVersion = "25.11";
      networking.hostName = "nimbo";
      networking.firewall.allowedTCPPorts = [authPort domainPort 5432 22];
      networking.resolvconf.enable = false;
      environment.etc."resolv.conf".text = "nameserver 8.8.8.8\n";

      # Headscale runs behind the host nginx; talk to the host directly instead
      # of hairpinning through the public address.
      networking.hosts.${containerHostAddress} = ["headscale.${domain}"];

      services.openssh.enable = true;

      # Root here means Docker and the compose secrets, so keep this list short.
      users.users.root.openssh.authorizedKeys.keys = [
        # Vincenzo (friend): tailnet-only, ACL-scoped to this container.
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHEPUkFe+2PobXLeXTbxsudwPxyHpVx5fQTPQ6U6hCSk"
        # Owner laptop (phoenix), default identity there.
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDM/Ia8zA09Ak7M7QCDrlBXVxuSnSDilhlp73vPjRGTq fds@fds"
      ];

      services.tailscale = {
        enable = true;
        openFirewall = true;
      };

      # Registration token from: headscale preauthkeys create --user personal --tags tag:nimbo
      # Store it in ${secretsDir}/tailscale-authkey, then restart this unit.
      systemd.services.nimbo-tailscale = {
        description = "Join the Headscale tailnet as tag:nimbo";
        requires = ["tailscaled.service"];
        wants = ["network-online.target"];
        after = ["network-online.target" "tailscaled.service"];
        path = [pkgs.coreutils pkgs.gnugrep pkgs.tailscale];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # Never block the container's boot: the login server lives on the host
          # side of the veth (192.168.108.10), which the host configures in
          # ExecStartPost, and that only runs after this container finishes
          # booting. A boot-blocking join deadlocks the container against the
          # host, so the timer below starts it once boot is done.
          TimeoutStartSec = "2min";
          Restart = "on-failure";
          RestartSec = "5min";
        };
        script = ''
          set -eu
          if tailscale status --json 2>/dev/null | grep -Eq '"BackendState":[[:space:]]*"Running"'; then
            exit 0
          fi
          key=${secretsDir}/tailscale-authkey
          if [ ! -s "$key" ]; then
            echo "nimbo: no $key, skipping tailnet join" >&2
            exit 0
          fi
          # Strip the trailing newline any writer adds to the key file.
          # Never accept advertised routes: the container must not reach the LAN
          # through the host subnet router.
          tailscale up \
            --authkey="$(tr -d '\n\r' < "$key")" \
            --hostname=nimbo \
            --login-server=https://headscale.${domain} \
            --accept-dns=false \
            --accept-routes=false
        '';
      };

      systemd.timers.nimbo-tailscale = {
        description = "Join the Headscale tailnet after boot";
        wantedBy = ["timers.target"];
        timerConfig.OnBootSec = "1min";
      };

      virtualisation.docker = {
        enable = true;
        enableOnBoot = false;
        autoPrune.enable = true;
        daemon.settings = {
          data-root = "${stateDir}/docker";
        };
      };

      environment.systemPackages = [
        pkgs.docker
        pkgs.docker-compose
        pkgs.git
        pkgs.openssh
      ];

      programs.ssh.knownHosts.github = {
        hostNames = ["github.com"];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };

      environment.etc."nimbo/.env".text = ''
        BACKEND_SECRETS_DIR=${secretsDir}
        BACKEND_HTTP_BIND_ADDRESS=0.0.0.0
        AUTH_PUBLIC_ISSUER=https://${appHost}
        AUTH_WEB_ORIGIN=https://${appHost}
        AUTH_WEB_REDIRECT_URI=https://${appHost}/auth/complete
        AUTH_EMAIL_PUBLIC_BASE_URL=https://${appHost}
        AUTH_TRUSTED_PROXY_CIDRS=${containerHostAddress}/32
        AUTH_GOOGLE_AUDIENCE=${googleClientId}
        AUTH_GOOGLE_ALLOWED_AZP=${googleClientId}
        DOMAIN_GHOST_ADMISSION_MODE=automatic
      '';

      environment.etc."nimbo/compose.override.yaml".text = ''
        services:
          auth-db:
            stop_grace_period: 60s
            healthcheck:
              interval: 10s
              timeout: 10s
              retries: 120
              start_period: 30s
          domain-db:
            stop_grace_period: 60s
            healthcheck:
              interval: 10s
              timeout: 10s
              retries: 120
              start_period: 30s
            # Docker ignores published ports on an internal-only network.
            networks:
              - domain-data
              - api
            ports:
              - 0.0.0.0:5432:5432
      '';

      systemd.services.nimbo-deploy = {
        description = "Deploy latest Nimbo (Fantasmini) compose stack";
        wants = ["network-online.target"];
        after = ["network-online.target" "docker.socket"];
        requires = ["docker.socket"];
        path = [
          pkgs.coreutils
          pkgs.diffutils
          pkgs.docker
          pkgs.docker-compose
          pkgs.glibc.bin
          pkgs.jq
          pkgs.openssl
        ];
        environment = {
          HOME = "/root";
        };
        serviceConfig = {
          Type = "oneshot";
          TimeoutStartSec = "45min";
        };
        script = ''
          set -eu
          install -d -m 0700 ${secretsDir}
          umask 0077

          # Bounded waits only. systemd terminates this unit at TimeoutStartSec,
          # and an unbounded wait here silently skipped the secret merge and the
          # compose up that pushes new configuration to the containers.
          docker_ready=""
          for _ in $(seq 1 60); do
            if docker info >/dev/null 2>&1; then
              docker_ready=1
              break
            fi
            sleep 2
          done
          if [ -z "$docker_ready" ]; then
            echo "nimbo: docker did not start" >&2
            exit 1
          fi

          # The checkout belongs to the operator: he pulls and deploys from
          # inside the container with his own credentials. This unit never
          # touches git, so nothing here can reset a local change away.

          # The image is built from this checkout and the app then drops to uid
          # 1000 before importing its sources. A checkout made under umask 0077
          # leaves files at 0600, and git keeps that mode for files it does not
          # rewrite, so normalise the tree on every deploy.
          chmod -R a+rX ${repoDir}

          for role in auth_db domain_db auth_runtime auth_gateway domain_api domain_jobs domain_deletion; do
            [ -s "${secretsDir}/''${role}_password" ] || openssl rand -hex 24 > "${secretsDir}/''${role}_password"
          done

          if [ ! -s "${secretsDir}/auth_private.pem" ]; then
            openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "${secretsDir}/auth_private.pem"
            openssl pkey -in "${secretsDir}/auth_private.pem" -pubout -out "${secretsDir}/auth_public.pem"
          fi

          [ -s "${secretsDir}/auth_config.json" ] || jq -n '{
            AUTH_SUBJECT_DIGEST_KEY: $k1,
            AUTH_NONCE_DIGEST_KEY: $k2,
            AUTH_REFRESH_DIGEST_KEY: $k3,
            AUTH_RATE_LIMIT_KEY: $k4,
            AUTH_EMAIL_TOKEN_DIGEST_KEY: $k5,
            AUTH_EMAIL_OUTBOX_ENCRYPTION_KEY: $k6
          }' \
            --arg k1 "$(openssl rand -base64 32)" \
            --arg k2 "$(openssl rand -base64 32)" \
            --arg k3 "$(openssl rand -base64 32)" \
            --arg k4 "$(openssl rand -base64 32)" \
            --arg k5 "$(openssl rand -base64 32)" \
            --arg k6 "$(openssl rand -base64 32)" > "${secretsDir}/auth_config.json"

          smtp_changed=0
          jq -s '.[0] * .[1]' "${secretsDir}/auth_config.json" /run/agenix/nimbo-smtp > "${secretsDir}/auth_config.json.tmp"
          cmp -s "${secretsDir}/auth_config.json" "${secretsDir}/auth_config.json.tmp" || smtp_changed=1
          mv "${secretsDir}/auth_config.json.tmp" "${secretsDir}/auth_config.json"

          ${compose} pull --ignore-buildable --ignore-pull-failures || true
          ${compose} up -d --build --remove-orphans
          [ "$smtp_changed" -eq 0 ] || ${compose} up -d --force-recreate auth
          docker image prune -af --filter "until=24h" >/dev/null 2>&1 || true
          docker builder prune -af --filter "until=24h" >/dev/null 2>&1 || true
        '';
      };

      systemd.timers.nimbo-deploy = {
        wantedBy = ["timers.target"];
        timerConfig = {
          OnBootSec = "2min";
          OnCalendar = "daily";
          Persistent = true;
          RandomizedDelaySec = "15min";
        };
      };
    };
  };

  systemd.services."container@nimbo" = {
    requires = ["nimbo-storage.service"];
    after = ["nimbo-storage.service"];
    serviceConfig = {
      CPUQuota = "200%";
      MemoryMax = "2G";
      MemorySwapMax = "0";
      # Container boot starts Docker lazily; keep a margin for systemd-nspawn.
      TimeoutStartSec = lib.mkForce "5min";
      TimeoutStopSec = lib.mkForce "45s";
    };
  };
}
