{ config, lib, ... }:
{
  # every host takes the newest release nixpkgs declares, so the state version
  # moves whenever a nixpkgs bump crosses a release. a host whose data has to
  # migrate first holds itself back by setting its own
  system.stateVersion = lib.mkDefault config.system.nixos.release;
}
