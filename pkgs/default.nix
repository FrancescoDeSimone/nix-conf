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
    # "13ft": bypass service is commented out in pegasus/services.nix.
    # "13ft" = pkgs.callPackage ./13ft.nix {inherit inputs;};
    rofi-gopass = pkgs.callPackage ./rofi-gopass.nix {gopass = pkgs.unstable.gopass;};
    gp-tui = pkgs.callPackage ./gp-tui.nix {gopass = pkgs.unstable.gopass;};
    gopass-securid = pkgs.callPackage ./gopass-securid.nix {inherit inputs; gopass = pkgs.unstable.gopass;};
    git-remote-sealed = pkgs.callPackage ./git-remote-sealed.nix {};
    clipvault = pkgs.callPackage ./clipvault.nix {inherit inputs;};
    jaro = pkgs.callPackage ./jaro.nix {inherit inputs;};
    adguard-exporter = pkgs.callPackage ./adguard-exporter.nix {inherit inputs;};
    bield = pkgs.callPackage ./bield.nix {};
    # lidarr-youtube-downloader: service removed in f1cb751; input commented out.
    # lidarr-youtube-downloader = pkgs.callPackage ./lidarr-youtube-downloader.nix {inherit inputs;};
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
    typetype-token = pkgs.callPackage ./typetype-token.nix {};
    typetype-web = pkgs.callPackage ./typetype-web.nix {};
  };
in
  basePackages
  // {
    ytdl-bot = pkgs.callPackage ./ytdl_bot.nix {inherit inputs;};
  }
