{
  pkgs,
  lib,
  host ? null,
  ...
}: {
  imports = [./dunst.nix ./firefox.nix ./mpv.nix ./rofi/rofi.nix ./pass.nix ./script.nix];

  modules.desktop.wayland.clipboard.manager = "cliphist";
  home.packages = with pkgs;
    [
      playerctl
      fira-code-symbols
      dragon-drop
      networkmanagerapplet
      fira-code
      pavucontrol
      oculante
      blueman
      unstable.finamp
    ]
    ++ lib.optional (host != "phoenix") obsidian
    ++ builtins.filter lib.attrsets.isDerivation (builtins.attrValues pkgs.nerd-fonts);
  fonts.fontconfig.enable = true;
  catppuccin.enable = true;
  catppuccin.autoEnable = true;
  catppuccin.flavor = "mocha";
  systemd.user = {
    enable = true;
    services.nm-applet = {
      Unit = {Description = "start nm-applet";};
      Install = {WantedBy = ["display-manager.target"];};
      Service = {ExecStart = "${pkgs.networkmanagerapplet}/bin/nm-applet";};
    };
  };
}
