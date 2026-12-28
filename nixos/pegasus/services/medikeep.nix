{
  config,
  pkgs,
  private,
  nginxLib,
  ...
}: let
  medikeepPort = config.my.services.medikeep.port;
  hostAddress = "192.168.109.10";
  localAddress = "192.168.109.11";
  stateDir = "/var/lib/medikeep";
  internalHost = "medikeep.${private.nginx.internalDomain}";
  hostPkgs = pkgs;
in {
  my.homepage.services.medikeep = {
    name = "MediKeep";
    group = "Daily";
    description = "Personal medical records";
    icon = "mdi-medical-bag";
    host = "medikeep.${nginxLib.internalDomain}";
  };

  networking.nat = {
    enable = true;
    internalInterfaces = ["ve-medikeep"];
    externalInterface = "eno1";
    enableIPv6 = true;
  };

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 root root -"
  ];

  containers.medikeep = {
    autoStart = true;
    privateNetwork = true;
    inherit hostAddress localAddress;

    bindMounts."${stateDir}" = {
      hostPath = stateDir;
      isReadOnly = false;
    };

    config = {pkgs, ...}: {
      imports = [
        ./ports.nix
        ../../../modules/nixos/medikeep
      ];

      _module.args.private = private;

      # Pass host-evaluated medikeep packages into the container rather than
      # re-evaluating flake inputs inside the container's own nixpkgs.
      my.services.medikeep = {
        enable = true;
        package = hostPkgs.medikeep;
        frontendPackage = hostPkgs.medikeep-frontend;
        listenAddress = "0.0.0.0";
        port = medikeepPort;
        dataDir = stateDir;
        corsAllowedOrigins = ["https://${internalHost}"];
        trustedProxyIps = [hostAddress "127.0.0.1"];
        cookieSecure = true;
        allowUserRegistration = false;
      };

      services.postgresql.package = pkgs.postgresql_17;

      networking.firewall = {
        enable = true;
        allowedTCPPorts = [medikeepPort];
      };

      networking.resolvconf.enable = false;
      environment.etc."resolv.conf".text = "nameserver 8.8.8.8";

      system.stateVersion = "25.11";
    };
  };

  services.nginx.virtualHosts."medikeep.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://${localAddress}:${toString medikeepPort}/";
    vhostConfig = nginxLib.largeTransferVhostConfig;
    tls = nginxLib.internalDomain;
  };
}
