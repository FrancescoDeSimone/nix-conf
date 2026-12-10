# Custom packages, that can be defined similarly to ones from nixpkgs
# You can build them using 'nix build .#example'
{
  pkgs,
  inputs,
  ...
}: let
  medikeepFrontend = pkgs.callPackage ./medikeep-frontend.nix {inherit inputs;};
  healthrecordBridge = pkgs.python3Packages.callPackage ./healthrecord-bridge.nix {
    inherit (pkgs) fetchurl lib;
  };

  basePackages = {
    "13ft" = pkgs.callPackage ./13ft.nix {inherit inputs;};
    rofi-pass-wayland = pkgs.callPackage ./rofi-pass.nix {backend = "wayland";};
    clipvault = pkgs.callPackage ./clipvault.nix {inherit inputs;};
    jaro = pkgs.callPackage ./jaro.nix {inherit inputs;};
    adguard-exporter = pkgs.callPackage ./adguard-exporter.nix {inherit inputs;};
    lidarr-youtube-downloader = pkgs.callPackage ./lidarr-youtube-downloader.nix {inherit inputs;};
    chatto = pkgs.callPackage ./chatto.nix {inherit inputs;};
    headroom-ai = pkgs.callPackage ./headroom-ai.nix {inherit inputs;};
    pass-securid = pkgs.callPackage ./pass-securid.nix {inherit inputs;};
    deemix = pkgs.callPackage ./deemix.nix {inherit inputs;};
    opengym-api = pkgs.callPackage ./opengym-api.nix {inherit inputs;};
    opengym-frontend = pkgs.callPackage ./opengym-frontend.nix {inherit inputs;};
    opennutrition = pkgs.callPackage ./opennutrition.nix {inherit inputs;};
    opennutrition-tools = pkgs.callPackage ./opennutrition-tools.nix {inherit inputs;};
    medikeep-frontend = medikeepFrontend;
    healthrecord-bridge = healthrecordBridge;
    medikeep = pkgs.callPackage ./medikeep.nix {
      medikeep-frontend = medikeepFrontend;
      healthrecord-bridge = healthrecordBridge;
      inherit inputs;
    };
    deemix-arr = pkgs.callPackage ./deemix-arr.nix {};
    deemix-cli = inputs.deemix.packages.${pkgs.stdenv.hostPlatform.system}.cli;
    omnidiff = inputs.omnidiff.packages.${pkgs.stdenv.hostPlatform.system}.default;
    typetype-downloader = pkgs.callPackage ./typetype-downloader.nix {
      go_1_27 = pkgs.go_1_27;
      inherit inputs;
    };
    typetype-server = pkgs.callPackage ./typetype-server.nix {};
    traccar = pkgs.callPackage ./traccar.nix {};
    typetype-token = pkgs.callPackage ./typetype-token.nix {};
    typetype-web = pkgs.callPackage ./typetype-web.nix {};
  };
in
  basePackages
  // {
    ytdl-bot = pkgs.callPackage ./ytdl_bot.nix {inherit inputs;};
  }
