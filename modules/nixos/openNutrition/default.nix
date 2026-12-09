{
  config,
  lib,
  pkgs,
  private,
  ...
}: let
  inherit
    (lib)
    mapAttrs
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optionalAttrs
    types
    ;

  cfg = config.my.services.openNutrition;

  defaultHost = "opennutrition.${private.nginx.domain}";

  bool = v:
    if v
    then "true"
    else "false";

  env =
    {
      PORT = toString cfg.port;
      DATABASE_URL = cfg.databaseUrl;
      APP_URL = cfg.appUrl;
      RP_ID = cfg.rpId;
      SESSION_DAYS = toString cfg.sessionDays;
      REGISTRATION_OPEN = bool cfg.registrationOpen;
      LOGIN_REQUIRED = bool cfg.loginRequired;
      TRUST_PROXY = bool cfg.trustProxy;
      AUTO_MIGRATE = "true";
      UPLOAD_DIR = "${toString cfg.dataDir}/uploads";
      MAX_UPLOAD_MB = toString cfg.maxUploadMb;
    }
    // optionalAttrs (cfg.openGymUrl != null) {
      OPENGYM_URL = cfg.openGymUrl;
    }
    // optionalAttrs (cfg.integrationOrigins != null) {
      INTEGRATION_ORIGINS = cfg.integrationOrigins;
    }
    # Last so users can override any derived value.
    // mapAttrs (_: v: toString v) cfg.settings;
in {
  options.my.services.openNutrition = {
    enable = mkEnableOption "the openNutrition nutrition & body-weight tracker";

    package = mkPackageOption pkgs "opennutrition" {};

    toolsPackage = mkPackageOption pkgs "opennutrition-tools" {};

    seedBundledFoods = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Seed the bundled USDA Foundation foods and supplement labels on the
        first boot, when the food tables are still empty. Safe to leave on:
        the job skips itself once any food exists.
      '';
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/opennutrition";
      description = "Persistent data directory (uploaded meal photos).";
    };

    databaseUrl = mkOption {
      type = types.str;
      default = "postgres://opennutrition@127.0.0.1:5432/opennutrition";
      description = ''
        DATABASE_URL for the server. The default uses the PostgreSQL role and
        database this module creates, with loopback trust authentication.
      '';
    };

    appUrl = mkOption {
      type = types.str;
      default = "https://${defaultHost}";
      description = "Public URL; https makes session cookies Secure.";
    };

    rpId = mkOption {
      type = types.str;
      default = defaultHost;
      description = ''
        WebAuthn relying party ID (passkey domain). Set the shared parent
        domain to reuse passkeys with openGym.
      '';
    };

    sessionDays = mkOption {
      type = types.ints.unsigned;
      default = 30;
      description = "Sign-in session lifetime in days.";
    };

    registrationOpen = mkOption {
      type = types.bool;
      default = true;
      description = "Allow new accounts. The first account is always allowed.";
    };

    loginRequired = mkOption {
      type = types.bool;
      default = true;
      description = "Require sign-in. Never disable on a public URL.";
    };

    trustProxy = mkOption {
      type = types.bool;
      default = false;
      description = "Trust X-Forwarded-For for rate limits (true behind nginx).";
    };

    maxUploadMb = mkOption {
      type = types.ints.positive;
      default = 10;
      description = "Largest retained meal photo, in MiB.";
    };

    openGymUrl = mkOption {
      type = types.nullOr types.str;
      default = "https://opengym.${private.nginx.domain}";
      description = "openGym server offered when linking body weight.";
    };

    integrationOrigins = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Browser origins allowed to call the openGym integration API.";
    };

    settings = mkOption {
      type = types.attrsOf (types.oneOf [types.str types.int types.bool]);
      default = {};
      example = {AI_PROVIDER = "ollama";};
      description = ''
        Extra environment variables. Applied last, so they can override any
        value derived from the options above.
      '';
    };
  };

  config = mkIf cfg.enable {
    services.postgresql = {
      enable = true;
      package = pkgs.postgresql_17;
      ensureDatabases = ["opennutrition"];
      ensureUsers = [
        {
          name = "opennutrition";
          ensureDBOwnership = true;
        }
      ];
      # One loopback-only trust line, ahead of the defaults, so the service
      # needs no password secret. Scoped to this database and role.
      authentication = lib.mkBefore ''
        #type database      DBuser          auth-method
        host  opennutrition opennutrition   127.0.0.1/32  trust
      '';
    };

    systemd.services.opennutrition-seed = mkIf cfg.seedBundledFoods {
      description = "Seed openNutrition bundled foods (first boot only)";
      wantedBy = ["multi-user.target"];
      before = ["opennutrition.service"];
      after = ["network-online.target" "postgresql.service"];
      wants = ["network-online.target"];
      requires = ["postgresql.service"];

      environment = {
        DATABASE_URL = cfg.databaseUrl;
      };

      # 0 = run the seed, 1 = skip. A missing table means migrations have not
      # run yet, so the seed runs and migrates first.
      serviceConfig = {
        Type = "oneshot";
        ExecCondition = pkgs.writeShellScript "opennutrition-seed-check" ''
          n=$(${pkgs.postgresql_17}/bin/psql '${cfg.databaseUrl}' -tAc \
            'select (select count(*) from foods) + (select count(*) from supplements)' 2>/dev/null || true)
          [ -z "$n" ] || [ "$n" -eq 0 ]
        '';
        ExecStart = "${cfg.toolsPackage}/bin/opennutrition-seed";

        DynamicUser = true;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateDevices = true;
      };
    };

    systemd.services.opennutrition = {
      description = "openNutrition nutrition & body-weight tracker (Next.js)";
      wantedBy = ["multi-user.target"];
      after = ["network-online.target" "postgresql.service"];
      wants = ["network-online.target"];
      requires = ["postgresql.service"];

      environment = env;

      serviceConfig = {
        ExecStart = "${cfg.package}/bin/opennutrition";
        DynamicUser = true;
        StateDirectory = "opennutrition";
        # ProtectSystem=strict makes the tree read-only; StateDirectory covers
        # the default dataDir, ReadWritePaths the custom one.
        ReadWritePaths = [cfg.dataDir];

        Restart = "on-failure";
        RestartSec = 5;

        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateDevices = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 - - -"
    ];
  };
}
