{
  config,
  lib,
  pkgs,
  private,
  ...
}: let
  inherit
    (lib)
    concatStringsSep
    mapAttrs
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optionalAttrs
    optionals
    types
    ;

  cfg = config.my.services.medikeep;

  defaultHost = "medikeep.${private.nginx.internalDomain}";

  boolStr = v:
    if v
    then "true"
    else "false";

  secretKeyPath =
    if cfg.secretKeyFile != null
    then cfg.secretKeyFile
    else "${cfg.dataDir}/secrets/secret_key";

  adminPasswordPath =
    if cfg.adminPasswordFile != null
    then cfg.adminPasswordFile
    else "${cfg.dataDir}/secrets/admin_default_password";

  appEnv =
    {
      HOST = cfg.listenAddress;
      PORT = toString cfg.port;
      STATIC_DIR = "${cfg.frontendPackage}/share/medikeep";
      UPLOAD_DIR = "${cfg.dataDir}/uploads";
      BACKUP_DIR = "${cfg.dataDir}/backups";
      TRASH_DIR = "${cfg.dataDir}/uploads/trash";
      LOG_DIR = "${cfg.dataDir}/logs";
      LOG_ROTATION_METHOD = "python";
      LOG_LEVEL = cfg.logLevel;

      SECRET_KEY_FILE = toString secretKeyPath;
      ADMIN_DEFAULT_PASSWORD_FILE = toString adminPasswordPath;

      CORS_ALLOWED_ORIGINS = concatStringsSep "," cfg.corsAllowedOrigins;
      AUTH_COOKIE_SECURE = boolStr cfg.cookieSecure;
      ALLOW_USER_REGISTRATION = boolStr cfg.allowUserRegistration;
      ALLOW_PRIVATE_INTEGRATION_URLS = boolStr cfg.allowPrivateIntegrationUrls;
      RELEASE_CHECK_ENABLED = boolStr cfg.releaseCheck;
      OCR_LANGUAGES = cfg.ocrLanguages;

      # Matplotlib writes its font cache on first PDF trend chart render.
      MPLCONFIGDIR = "${cfg.dataDir}/cache/matplotlib";
    }
    // (
      if cfg.database.createLocally
      then {
        # TCP loopback so pg_dump / psql backup and restore pass
        # SecurityValidator.validate_connection_params (which expects a host).
        DATABASE_URL = "postgresql://${cfg.user}@127.0.0.1:${toString config.services.postgresql.settings.port}/${cfg.database.name}";
      }
      else
        optionalAttrs (cfg.database.url != null) {
          DATABASE_URL = cfg.database.url;
        }
    )
    // optionalAttrs (cfg.trustedProxyIps != []) {
      TRUSTED_PROXY_IPS = concatStringsSep "," cfg.trustedProxyIps;
    }
    # Applied last so callers can override any derived setting.
    // mapAttrs (_: v:
      if builtins.isBool v
      then boolStr v
      else toString v)
    cfg.settings;
in {
  options.my.services.medikeep = {
    enable = mkEnableOption "MediKeep personal medical records server";

    package = mkPackageOption pkgs "medikeep" {};

    frontendPackage = mkPackageOption pkgs "medikeep-frontend" {};

    listenAddress = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Address Uvicorn binds to.";
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/medikeep";
      description = "Persistent directory for uploads, backups, logs, and auto-generated secrets.";
    };

    user = mkOption {
      type = types.str;
      default = "medikeep";
      description = "System user running MediKeep and owning its local PostgreSQL database.";
    };

    group = mkOption {
      type = types.str;
      default = "medikeep";
      description = "System group running MediKeep.";
    };

    database = {
      createLocally = mkOption {
        type = types.bool;
        default = true;
        description = "Provision a local PostgreSQL database and role for MediKeep.";
      };

      name = mkOption {
        type = types.str;
        default = "medikeep";
        description = "PostgreSQL database name.";
      };

      url = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Explicit SQLAlchemy DATABASE_URL when database.createLocally is false.";
      };
    };

    secretKeyFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        File containing SECRET_KEY (>= 32 chars). When null, a persistent key is
        generated once at ${cfg.dataDir}/secrets/secret_key.
      '';
    };

    adminPasswordFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        File containing the bootstrap password for the initial `admin` account.
        When null, a random password is generated once at
        ${cfg.dataDir}/secrets/admin_default_password.
      '';
    };

    environmentFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Optional systemd EnvironmentFile with additional secrets (SSO, etc.).";
    };

    corsAllowedOrigins = mkOption {
      type = types.listOf types.str;
      default = ["https://${defaultHost}"];
      description = "Allowed CORS origins.";
    };

    trustedProxyIps = mkOption {
      type = types.listOf types.str;
      default = [];
      description = ''
        Reverse-proxy addresses/CIDRs whose X-Forwarded-For / X-Real-IP headers
        MediKeep trusts. Empty uses upstream's loopback + RFC1918 default.
      '';
    };

    cookieSecure = mkOption {
      type = types.bool;
      default = true;
      description = "Set the Secure flag on the session cookie (enable behind HTTPS nginx).";
    };

    allowUserRegistration = mkOption {
      type = types.bool;
      default = false;
      description = "Allow self-service account registration on the login screen.";
    };

    allowPrivateIntegrationUrls = mkOption {
      type = types.bool;
      default = true;
      description = "Allow Paperless-ngx / Papra integration URLs on RFC1918/loopback networks.";
    };

    releaseCheck = mkOption {
      type = types.bool;
      default = false;
      description = "Check GitHub for newer MediKeep releases in the background.";
    };

    ocrLanguages = mkOption {
      type = types.str;
      default = "eng+ita";
      description = "Plus-separated Tesseract language codes for lab PDF OCR fallback.";
    };

    logLevel = mkOption {
      type = types.enum ["DEBUG" "INFO" "WARNING" "ERROR" "CRITICAL"];
      default = "INFO";
      description = "Application and Uvicorn log verbosity.";
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Open the MediKeep HTTP port in the firewall.";
    };

    settings = mkOption {
      type = types.attrsOf (types.oneOf [types.str types.int types.bool]);
      default = {};
      description = "Extra MediKeep environment variables applied after module options.";
    };
  };

  config = mkIf cfg.enable {
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = cfg.dataDir;
    };

    users.groups.${cfg.group} = {};

    services.postgresql = mkIf cfg.database.createLocally {
      enable = true;
      ensureDatabases = [cfg.database.name];
      ensureUsers = [
        {
          name = cfg.user;
          ensureDBOwnership = true;
        }
      ];
      # Allow the local medikeep service user to connect over 127.0.0.1 without a
      # static password in DATABASE_URL while keeping other TCP roles untouched:
      # pg_dump and psql require a host in MediKeep's SecurityValidator.
      authentication = lib.mkBefore ''
        host ${cfg.database.name} ${cfg.user} 127.0.0.1/32 trust
        host ${cfg.database.name} ${cfg.user} ::1/128      trust
      '';
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/uploads 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/uploads/trash 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/backups 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/logs 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/secrets 0700 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/cache 0750 ${cfg.user} ${cfg.group} -"
      "d ${cfg.dataDir}/cache/matplotlib 0750 ${cfg.user} ${cfg.group} -"
    ];

    systemd.services.medikeep = {
      description = "MediKeep personal medical records server";
      wantedBy = ["multi-user.target"];
      after =
        ["network-online.target"]
        ++ optionals cfg.database.createLocally ["postgresql.service"];
      wants = ["network-online.target"];
      requires = optionals cfg.database.createLocally ["postgresql.service"];

      environment = appEnv;

      preStart = ''
        umask 0077
        ${lib.optionalString (cfg.secretKeyFile == null) ''
          if [ ! -s "${secretKeyPath}" ]; then
            ${pkgs.openssl}/bin/openssl rand -hex 32 > "${secretKeyPath}"
          fi
        ''}
        ${lib.optionalString (cfg.adminPasswordFile == null) ''
          if [ ! -s "${adminPasswordPath}" ]; then
            ${pkgs.openssl}/bin/openssl rand -base64 24 | ${pkgs.coreutils}/bin/tr -d '\n' > "${adminPasswordPath}"
          fi
        ''}
      '';

      serviceConfig =
        {
          ExecStart = "${cfg.package}/bin/medikeep";
          User = cfg.user;
          Group = cfg.group;
          WorkingDirectory = cfg.dataDir;
          ReadWritePaths = [cfg.dataDir];

          Restart = "on-failure";
          RestartSec = 5;

          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateDevices = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
        }
        // optionalAttrs (cfg.environmentFile != null) {
          EnvironmentFile = cfg.environmentFile;
        };
    };

    networking.firewall.allowedTCPPorts = optionals cfg.openFirewall [cfg.port];
  };
}
