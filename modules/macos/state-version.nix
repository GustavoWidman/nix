{ config, lib, ... }:
{
  # every mac takes the newest state version nix-darwin knows, so it moves
  # whenever a nix-darwin bump adds one. a mac that has to migrate first holds
  # itself back by setting its own
  system.stateVersion = lib.mkDefault config.system.maxStateVersion;
}
