{
  inputs,
  nginxLib,
  ...
}: {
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
