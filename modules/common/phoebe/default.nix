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
    # altar's disk runs close to full, so a node's metrics stop at 10 GB,
    # whichever comes first of that and the 90 days phoebe keeps
    node.retention.metricsSize = "10GB";
    # for the same reason its loki takes logs until the disk is 99% full. the
    # default of 90% leaves over 45 GB unused
    node.logsDiskLimit = mkIf config.isDevServer 0.99;
    # dnsproxy logs an error for each try that an upstream doesn't answer, and
    # tries again over a new connection. a laptop that wakes up does that by the
    # dozen. an upstream that fails for good is an "exchange failed", which
    # still goes to the nodes
    logs.ignore = lib.genAttrs [ "dnsproxy.service" "/var/log/dnsproxy.log" ] (_: [
      "ERROR response received "
    ]);
  };
}
