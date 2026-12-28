{ lib, ... }:
{
  home-manager.sharedModules = [
    (
      { config, ... }:
      {
        programs.go = lib.enabled {
          # go itself comes with the machine's packages
          package = null;
          # go's own default is a visible ~/go
          env.GOPATH = "${config.home.homeDirectory}/.go";
        };
      }
    )
  ];
}
