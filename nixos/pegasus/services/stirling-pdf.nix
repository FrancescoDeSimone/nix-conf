{
  config,
  nginxLib,
  ...
}: let
  pdfUiAnubisUpstream = "http://unix:${config.services.anubis.instances."pdf-ui".settings.BIND}";
in {
  my.homepage.services.pdf = {
    name = "Stirling PDF";
    group = "Utilities";
    description = "PDF conversion and editing";
    icon = "mdi-file-pdf-box";
    host = "pdf.${nginxLib.internalDomain}";
  };

  services.stirling-pdf = {
    enable = true;
    environment = {
      # Advanced HTML ops pull in heavy/abuse-prone processing; disable for public exposure
      INSTALL_BOOK_AND_ADVANCED_HTML_OPS = "false";
      SERVER_PORT = toString config.my.services.stirling-pdf.port;
    };
  };
  networking.firewall.allowedTCPPorts = [];

  services.nginx.virtualHosts."pdf.${nginxLib.domain}" = nginxLib.mkVhost {
    public = true;
    extraConfig = nginxLib.mkVhostConfig {
      csp = nginxLib.defaultAppCsp;
      extraConfig = nginxLib.largeTransferTimeouts;
      rules = nginxLib.defaultAppRules;
    };
    locations = nginxLib.mkAnubisUiLocations {
      anubisUpstream = pdfUiAnubisUpstream;
      rootExtraConfig = ''
        client_max_body_size 100M;
      '';
    };
  };

  services.nginx.virtualHosts."pdf.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.stirling-pdf.port}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
