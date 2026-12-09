{
  config,
  lib,
  pkgs,
  private,
  ... }:
let
  inherit
    (lib)
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optionalAttrs
    types
    ;

  cfg = config.my.services.openNutrition;

  defaultHost = "openNutrition.${private.nginx.internalDomain}";

in {
  options.my.services.openNutrition = {
    enable = mkEnableOption "openNutrition food, supplement and body-weight tracker";

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/openNutrition";
      description = "Persistent data directory for openNutrition.";
    };

    nginxHost = mkOption {
      type = types.str;
      default = "";
      description = "Hostname for nginx reverse proxy (defaults to nutrition.<internalDomain>).";
    };
  };

  config = mkIf cfg.enable {
    # Ensure data directory exists
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 - - -"
    ];

    # Note: nginx reverse proxy vhost for openNutrition is already configured in
    # nixos/pegasus/services/nginx.nix (nutrition.<internalDomain> → 127.0.0.1:3000).
    # The openNutrition Docker container should be running on port 3000.
  };
}