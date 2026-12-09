{
  config,
  private,
  ...
}: {
  imports = [../../../modules/nixos/openNutrition];

  my.services.openNutrition = {
    enable = true;
    trustProxy = true;
    # Public host: only the first account and invite codes can register.
    registrationOpen = false;
    integrationOrigins = "https://opengym.${private.nginx.domain}";
  };
}
