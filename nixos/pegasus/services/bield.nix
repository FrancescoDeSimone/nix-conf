{
  config,
  pkgs,
  private,
  ...
}: let
  tailnetHost = "pegasus.tail.${private.nginx.domain}";
  port = config.my.services.bield.port;
in {
  my.homepage.services.bield = {
    name = "Bield";
    group = "Network";
    description = "Self-hosted control plane for the tailnet";
    icon = "mdi-server-network";
    host = tailnetHost;
    # Host mode serves only the tailnet IP and authenticates through Tailscale
    # WhoIs, so nginx cannot front it without OIDC + BIELD_HTTP_LISTEN.
    href = "http://${tailnetHost}:${toString port}";
  };

  users.users.bield = {
    isSystemUser = true;
    group = "bield";
    description = "Bield control plane";
  };
  users.groups.bield = {};

  environment.systemPackages = [pkgs.bield];

  systemd.services.bield = {
    description = "Bield tailnet control plane";
    wantedBy = ["multi-user.target"];
    after = ["tailscaled.service"];
    wants = ["tailscaled.service"];
    path = [pkgs.systemd];
    environment.BIELD_DATA_DIR = "/var/lib/bield";
    serviceConfig = {
      ExecStart = "${pkgs.bield}/bin/bield serve --tailscale host --port ${toString port}";
      User = "bield";
      Group = "bield";
      StateDirectory = "bield";
      StateDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = "5s";
      UMask = "0077";
      NoNewPrivileges = true;
      CapabilityBoundingSet = "";
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictSUIDSGID = true;
      RestrictRealtime = true;
      LockPersonality = true;
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [port];
}
