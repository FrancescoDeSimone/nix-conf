{
  pkgs,
  inputs,
  outputs,
  ...
}: {
  programs.zsh.enable = true;

  users.users.thinkcentre = {
    isNormalUser = true;
    description = "thinkcentre";
    extraGroups = ["networkmanager" "wheel" "deemix" "render" "video"];
    shell = pkgs.zsh;
  };

  users.groups.thinkcentre = {};

  home-manager = {
    extraSpecialArgs = {
      inherit inputs outputs;
      host = "pegasus";
    };
    useGlobalPkgs = true;
    useUserPackages = false;
    users.thinkcentre = {
      imports = [
        ../../home-manager/pegasus.nix
        inputs.catppuccin.homeModules.catppuccin
      ];
    };
  };
}
