{pkgs, ...}: {
  home.packages = [pkgs.rofi-pass-wayland];

  programs.rofi = {
    enable = true;
    package = pkgs.rofi.override {
      plugins = with pkgs; [
        rofi-calc
        rofi-top
        rofi-vpn
      ];
    };
    settings = {
      modi = "drun,ssh,calc,top,filebrowser";
      terminal = "${pkgs.foot}/bin/foot";
    };
    theme = "~/.nix-profile/share/rofi/themes/Arc-Dark.rasi";
  };
  catppuccin.rofi.enable = false;
}
