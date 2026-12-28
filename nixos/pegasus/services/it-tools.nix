{
  config,
  pkgs,
  nginxLib,
  ...
}: let
  itToolsInternalHost = "it-tools.pegasus.lan";
  itToolsUiAnubisUpstream = "http://unix:${config.services.anubis.instances."it-tools-ui".settings.BIND}";

  # Fonts used by the figlet demo on the IT Tools landing page.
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

  itToolsBaseConfig =
    nginxLib.defaultAppVhostConfig
    + ''
      index index.html;
      location /fonts/ { alias ${figletFonts}/; }
    '';

  itToolsInternalConfig = itToolsBaseConfig + nginxLib.tailnetOnlyAccess;
in {
  my.homepage.services.it-tools = {
    name = "IT Tools";
    group = "Utilities";
    description = "Developer and IT toolkit";
    icon = "mdi-tools";
    host = "it-tools.${nginxLib.internalDomain}";
  };

  services.nginx.virtualHosts = {
    "${itToolsInternalHost}" = {
      serverName = itToolsInternalHost;
      listen = [
        {
          addr = "127.0.0.1";
          port = config.my.services.it-tools.port;
        }
      ];
      root = "${pkgs.it-tools}/lib";
      extraConfig = itToolsInternalConfig;
    };

    "it-tools.${nginxLib.internalDomain}" = {
      forceSSL = true;
      useACMEHost = nginxLib.internalDomain;
      root = "${pkgs.it-tools}/lib";
      extraConfig = itToolsInternalConfig;
    };

    "it-tools.${nginxLib.domain}" = nginxLib.mkVhost {
      public = true;
      extraConfig = nginxLib.defaultAppVhostConfig;
      locations = nginxLib.mkAnubisUiLocations {
        anubisUpstream = itToolsUiAnubisUpstream;
      };
    };
  };
}
