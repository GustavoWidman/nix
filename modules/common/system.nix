{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    attrNames
    filterAttrs
    head
    mkConst
    mkOption
    hasPrefix
    types
    ;
in
{
  options = {
    metadata = mkOption {
      type = types.submodule {
        options.hostname = mkOption {
          type = types.str;
        };
        options.class = mkOption {
          type = lib.types.enum [
            "nixos"
            "darwin"
          ];
        };
        options.type = mkOption {
          type = lib.types.enum [
            "desktop"
            "server"
            "dev-server"
          ];
        };
        options.architecture = mkOption {
          type = lib.types.enum [
            "aarch64-linux"
            "x86_64-linux"
            "aarch64-darwin"
            "x86_64-darwin"
          ];
          default = pkgs.stdenv.hostPlatform.system;
        };
        # systems the machine builds for besides its own `architecture`
        options.extra-platforms = mkOption {
          type = lib.types.listOf (
            lib.types.enum [
              "aarch64-linux"
              "x86_64-linux"
              "aarch64-darwin"
              "x86_64-darwin"
            ]
          );
          default = [ ];
        };
        # an admin's age host key opens every secret, so it can rekey them
        # and bootstrap new machines, and root on every nixos machine takes
        # its ssh host key; keys.nix reads both as `admins` and `ssh.admins`
        options.admin = mkOption {
          type = types.bool;
          default = false;
        };
        # its tailnet IPv4 address, `tailscale ip -4`. a machine without one
        # is left out of phoebe's registry, and runs no phoebe, until it has one
        options.address = mkOption {
          type = types.nullOr types.str;
          default = null;
        };
        # the share of each disk phoebe wants free, below which it pages.
        # phoebe's own default is a tenth
        options.phoebe.minDiskFree = mkOption {
          type = types.numbers.between 0 1;
          default = 0.1;
        };
        # the alerts phoebe never fires for this machine, by name, such as
        # DiskAlmostFull. phoebe refuses a name it has no alert for
        options.phoebe.mute = mkOption {
          type = types.listOf types.str;
          default = [ ];
        };
      };
    };

    isLinux = mkConst <| config.metadata.class == "nixos";
    isDarwin = mkConst <| config.metadata.class == "darwin";

    isDesktop = mkConst <| config.metadata.type == "desktop";
    isDevServer = mkConst <| config.metadata.type == "dev-server";
    isDev = mkConst <| (config.metadata.type == "dev-server" || config.metadata.type == "desktop");

    mainUser =
      mkConst
      <| head
      <| attrNames
      <| filterAttrs (
        _: value:
        value.home != null
        && hasPrefix (if config.isDarwin then "/Users/" else "/home/") value.home
        && value.isMainUser
      ) config.users.users;
  };
}
