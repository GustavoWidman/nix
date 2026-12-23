# phoebe, the fleet's metrics, logs and alerts: every machine runs its agent,
# and the nodes in lib.phoebeFleet also store everything and alert. its
# module comes from lib/system.nix's fleetInputs.
{ config, lib, ... }:
let
  inherit (lib) mkIf;
in
{
  services.phoebe = {
    enable = lib.phoebeFleet.machines ? ${config.networking.hostName};
    fleet = lib.phoebeFleet;
    # lab's and altar's disks run close to full, so a node's metrics stop at
    # 10 GB, whichever comes first of that and the 90 days phoebe keeps
    node.retention.metricsSize = "10GB";
    # for the same reason their loki takes logs until the disk is 99% full.
    # its default of 90% leaves over 45 GB unused on either
    node.logsDiskLimit = mkIf config.isDevServer 0.99;
  };
}
