{lib, ...}: {
  options.my.homepage.services = lib.mkOption {
    default = {};
    description = "Homepage dashboard cards contributed by service modules.";
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        name = lib.mkOption {type = lib.types.str;};
        group = lib.mkOption {
          type = lib.types.str;
          default = "Other";
        };
        description = lib.mkOption {type = lib.types.str;};
        icon = lib.mkOption {
          type = lib.types.str;
          default = "mdi-application-outline";
        };
        host = lib.mkOption {type = lib.types.str;};
        href = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        widget = lib.mkOption {
          type = lib.types.attrs;
          default = {};
        };
      };
    });
  };
}
