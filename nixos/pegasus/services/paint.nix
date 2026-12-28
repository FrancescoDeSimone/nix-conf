{
  inputs,
  nginxLib,
  ...
}: {
  my.homepage.services.paint = {
    name = "Paint";
    group = "Daily";
    description = "p5aint drawing app";
    icon = "mdi-draw";
    host = "paint.${nginxLib.domain}";
  };

  services.nginx.virtualHosts."paint.${nginxLib.domain}" = nginxLib.mkVhost {
    public = true;
    root = "${inputs.p5aint}";
    extraConfig =
      nginxLib.largeTransferVhostConfig
      + ''
        index index.html;
      '';
  };
}
