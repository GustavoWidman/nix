{ config, lib, ... }:
{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "bak";

    sharedModules = [
      (
        { config, ... }:
        {
          # every profile takes the newest state version home-manager knows,
          # so it moves whenever a home-manager bump adds one
          home.stateVersion = lib.mkDefault config.home.version.release;

          manual.json.enable = false;
          manual.manpages.enable = false;
        }
      )
    ];
  };

  # re-expose hm packages to system
  environment.systemPackages = config.home-manager.users.${config.mainUser}.home.packages;
}
