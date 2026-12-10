{
  config,
  pkgs,
  nginxLib,
  ...
}: let
  itToolsInternalHost = "it-tools.pegasus.lan";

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

  itToolsExtraConfig =
    nginxLib.defaultAppVhostConfig
    + ''
      ${nginxLib.tailnetOnlyAccess}
      index index.html;
      location /fonts/ { alias ${figletFonts}/; }
    '';
in {
  services.nginx.virtualHosts = {
    "${itToolsInternalHost}" = {
      serverName = itToolsInternalHost;
      listen = [
        {
          addr = "0.0.0.0";
          port = config.my.services.it-tools.port;
        }
      ];
      root = "${pkgs.it-tools}/lib";
      extraConfig = itToolsExtraConfig;
    };

    "it-tools.${nginxLib.internalDomain}" = {
      forceSSL = true;
      useACMEHost = nginxLib.internalDomain;
      root = "${pkgs.it-tools}/lib";
      extraConfig = itToolsExtraConfig;
    };
  };
}
