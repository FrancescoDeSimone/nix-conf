{
  pkgs,
  config,
  private,
  lib,
  nginxLib,
  ...
}: let
  provider = private.nginx.provider;
  providerStatistic = private.nginx.provider-statistic;

  capitalize = s:
    if (builtins.stringLength s) > 0
    then (lib.toUpper (builtins.substring 0 1 s)) + (builtins.substring 1 (builtins.stringLength s) s)
    else s;

  titleCase = s: lib.concatMapStringsSep " " capitalize (lib.splitString "-" s);

  groupOrder = [
    "Daily"
    "Media"
    "Network"
    "Observability"
    "Utilities"
    "Other"
  ];

  groupLayouts = {
    Daily = {
      icon = "mdi-home-outline";
      style = "row";
      columns = 3;
    };
    Media = {
      icon = "mdi-play-circle-outline";
      style = "row";
      columns = 4;
    };
    Network = {
      icon = "mdi-lan";
      style = "row";
      columns = 3;
    };
    Observability = {
      icon = "mdi-chart-box-outline";
      style = "row";
      columns = 3;
    };
    Utilities = {
      icon = "mdi-tools";
      style = "row";
      columns = 2;
    };
    Other = {
      icon = "mdi-application-outline";
      style = "row";
      columns = 4;
    };
    External = {
      icon = "mdi-open-in-new";
      style = "row";
      columns = 2;
    };
  };

  serviceEntries = lib.sort (a: b: a.displayName < b.displayName) (
    lib.mapAttrsToList
    (id: service: let
      displayName = service.name;
      widgetConfig = service.widget;
    in {
      inherit displayName;
      group = service.group;
      item = {
        "${displayName}" =
          {
            inherit id;
            href =
              if service.href != null
              then service.href
              else "https://${service.host}";
            inherit (service) description icon;
          }
          // lib.optionalAttrs (widgetConfig != {}) {
            widget = widgetConfig;
          };
      };
    })
    config.my.homepage.services
  );

  presentGroups = builtins.filter (group: builtins.elem group entryGroups) groupOrder;

  entryGroups = lib.unique (map (entry: entry.group) serviceEntries);

  layout =
    map (group: {"${group}" = groupLayouts.${group};}) presentGroups
    ++ [
      {
        External = groupLayouts.External;
      }
    ];

  manualItems = {
    Network = [
      {
        "FRITZ!Box" = {
          href = "http://192.168.188.1";
          description = "Router and network gateway";
          icon = "mdi-router-network";
          widget = {
            type = "fritzbox";
            url = "http://192.168.188.1";
          };
        };
      }
    ];
  };

  serviceGroups =
    lib.concatMap
    (group: let
      autoItems = map (entry: entry.item) (lib.filter (entry: entry.group == group) serviceEntries);
      extra = manualItems.${group} or [];
      items = autoItems ++ extra;
    in
      lib.optional (items != []) {"${group}" = items;})
    groupOrder;
in {
  systemd.services.homepage-dashboard.environment = {
    HOMEPAGE_ALLOWED_HOSTS = lib.mkForce "homepage.${private.nginx.internalDomain}";
  };

  services.homepage-dashboard = {
    enable = true;
    openFirewall = false;
    listenPort = config.my.services.homepage.port;
    package = pkgs.unstable.homepage-dashboard;
    # `HOMEPAGE_VAR_ADGUARD_PASS`, consumed by the AdGuard widget in adguard.nix,
    # comes from the agenix secret `adguard-admin`; systemd reads the root-only
    # file before dropping privileges to DynamicUser.
    environmentFiles = [config.age.secrets."adguard-admin".path];

    settings = {
      title = "Pegasus";
      description = "Daily services, media, and observability";
      theme = "dark";
      color = "slate";
      headerStyle = "boxedWidgets";
      iconStyle = "theme";
      cardBlur = "md";
      fullWidth = true;
      useEqualHeights = true;
      disableCollapse = true;
      hideVersion = true;
      disableUpdateCheck = true;
      hideErrors = true;
      disableIndexing = true;
      inherit layout;
      quicklaunch = {
        provider = "duckduckgo";
        searchDescriptions = true;
        showSearchSuggestions = true;
        mobileButtonPosition = "bottom-right";
      };
    };

    services = serviceGroups;

    bookmarks = [
      {
        External = [
          {
            "${titleCase provider} Stats" = [
              {
                href = providerStatistic;
                description = "Upstream provider analytics";
                icon = "mdi-chart-line";
                target = "_blank";
              }
            ];
          }
        ];
      }
    ];

    widgets = [
      {
        search = {
          provider = [
            "duckduckgo"
            "google"
          ];
          target = "_blank";
          showSearchSuggestions = true;
        };
      }
      {
        resources = {
          cpu = true;
          disk = "/";
          memory = true;
        };
      }
      {
        datetime = {
          text_size = "xl";
          format = {
            dateStyle = "medium";
            timeStyle = "short";
            hourCycle = "h23";
          };
        };
      }
    ];

    customCSS = ''
      :root {
        --pegasus-card: linear-gradient(180deg, rgba(15, 23, 42, 0.76), rgba(15, 23, 42, 0.52));
        --pegasus-card-hover: linear-gradient(180deg, rgba(30, 41, 59, 0.84), rgba(30, 41, 59, 0.62));
        --pegasus-border: rgba(148, 163, 184, 0.16);
        --pegasus-glow: rgba(56, 189, 248, 0.18);
      }

      body {
        background-image:
          radial-gradient(circle at top left, rgba(56, 189, 248, 0.16), transparent 26rem),
          radial-gradient(circle at top right, rgba(168, 85, 247, 0.14), transparent 22rem),
          linear-gradient(180deg, rgba(15, 23, 42, 0.98), rgba(2, 6, 23, 1));
        background-attachment: fixed;
      }

      .service-card,
      .bookmark > a,
      .widget-container {
        border: 1px solid var(--pegasus-border);
        background: var(--pegasus-card) !important;
        box-shadow: 0 14px 36px rgba(2, 6, 23, 0.28);
      }

      .service-card:hover,
      .bookmark > a:hover,
      .widget-container:hover {
        background: var(--pegasus-card-hover) !important;
        border-color: rgba(125, 211, 252, 0.24);
        box-shadow:
          0 18px 44px rgba(2, 6, 23, 0.34),
          0 0 0 1px var(--pegasus-glow);
        transform: translateY(-1px);
      }

      .service-group-name,
      .bookmark-group-name {
        letter-spacing: 0.03em;
      }

      .service-icon,
      .bookmark-icon,
      .service-group-icon,
      .bookmark-group-icon {
        filter: drop-shadow(0 10px 18px rgba(15, 23, 42, 0.35));
      }

      .service-name,
      .bookmark-name {
        font-weight: 600;
      }

      .service-description,
      .bookmark-description {
        opacity: 0.82;
      }

      .service-tags {
        padding-top: 0.35rem;
        padding-right: 0.35rem;
      }

      .information-widget-search input {
        font-size: 0.95rem;
      }

      .information-widget-datetime .information-widget-label {
        letter-spacing: 0.08em;
        text-transform: uppercase;
      }

      @media (max-width: 768px) {
        body {
          background-image:
            radial-gradient(circle at top center, rgba(56, 189, 248, 0.14), transparent 18rem),
            linear-gradient(180deg, rgba(15, 23, 42, 0.98), rgba(2, 6, 23, 1));
        }

        .service-card,
        .bookmark > a,
        .widget-container {
          box-shadow: 0 10px 28px rgba(2, 6, 23, 0.22);
        }
      }
    '';
  };

  services.nginx.virtualHosts."homepage.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.homepage.port}/";
    vhostConfig = nginxLib.defaultAppVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
