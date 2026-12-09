{
  config,
  private,
  ... }:
let
  inherit (config.my.services.openNutrition) enable dataDir nginxHost;
in {
  imports = [
    ../modules/nixos/openNutrition
  ];

  services.opennutrition = {
    enable = enable;
    # nginx host defaults to nutrition.<internalDomain> if not set
    nginxHost = nginxHost;
  };
}