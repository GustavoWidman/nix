{
  config,
  lib,
  pkgs,
  rift,
  ...
}:
lib.mkIf config.isDesktop {
  services.rift = {
    enable = true;
    config = ./config.toml;
    # The fork cycles workspace windows in layout order (see config.toml).
    package = rift.packages.${pkgs.stdenv.hostPlatform.system}.rift;
  };

  # system.activationScripts.rift.text = ''
  #   ${pkgs.rift}/bin/rift service install
  #   ${pkgs.rift}/bin/rift service restart
  # '';

  home-manager.sharedModules = [
    {
      xdg.configFile."rift/config.toml".source = ./config.toml;
    }
  ];
}
