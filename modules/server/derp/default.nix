# the tailnet's own DERP region, r3dlust: a derper on each machine in `nodes`,
# meshed so that a client on one node still reaches a client that is on the
# other. it is one region of several nodes rather than a region per machine
# because the machines share an Oracle availability domain: regions that close
# tie on latency, and clients keep moving their home between them, while inside
# one region a client dials the nodes in the policy's order and only moves on
# when one fails. Tailscale documents one server per region for servers of
# your own; several meshed nodes per region is how its own regions run, and
# what derper's -mesh-with is for.
#
# every machine homes here, so that one on a network that blocks Tailscale's
# own relays still reaches every peer's home. the tailnet policy drops
# Tailscale's São Paulo region, which ties with this one on latency, and keeps
# the rest: the nearest, Miami, is over 100 ms away, so no machine picks it
# while this region answers, and every machine moves to it when both nodes are
# down. the policy carries the region with the nodes in this order:
#
#   "derpMap": {
#     "Regions": {
#       "11": null,
#       "900": {
#         "RegionID": 900,
#         "RegionCode": "r3dlust",
#         "RegionName": "r3dlust",
#         "Nodes": [
#           {
#             "Name": "900a",
#             "RegionID": 900,
#             "HostName": "derp-2.r3dlust.com",
#             "IPv4": "144.22.211.110",
#             "IPv6": "none"
#           },
#           {
#             "Name": "900b",
#             "RegionID": 900,
#             "HostName": "derp-1.r3dlust.com",
#             "IPv4": "144.22.180.239",
#             "IPv6": "none"
#           }
#         ]
#       }
#     }
#   }
#
# with each node's address in the map, clients dial it without a DNS lookup,
# which a network that blocks Tailscale may also filter; the certificate is
# still checked against the name. the oracles have no IPv6.
{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    concatStringsSep
    filterAttrs
    getExe'
    mapAttrsToList
    mkForce
    mkIf
    ;

  nodes = {
    oracle-1 = {
      domain = "derp-1.r3dlust.com";
      address = "144.22.180.239";
    };
    oracle-2 = {
      domain = "derp-2.r3dlust.com";
      address = "144.22.211.110";
    };
  };

  host = config.networking.hostName;
  domain = nodes.${host}.domain or null;

  # every other node, as derper's name/address pairs: the mesh dials the
  # address and checks the name's certificate, so it needs no DNS either
  peers =
    nodes
    |> filterAttrs (name: _: name != host)
    |> mapAttrsToList (_: node: "${node.domain}/${node.address}");

  cfg = config.services.tailscale.derper;
in
{
  config = mkIf (domain != null) {
    cloudflare.dns.${domain}.a = { };

    # 64 lowercase hex characters, the same on every node
    secrets.derp-mesh-key.file = ./mesh-key.age;

    services.tailscale.derper = {
      enable = true;
      port = 48822;
      inherit domain;
      # the stun port; upstreamer serves tcp 443
      openFirewall = true;
      verifyClients = true;
      configureNginx = false;
    };

    # the nixos module has no mesh options. derper runs as a dynamic user, so
    # the key reaches it as a credential, read when it starts: a new key
    # restarts it
    systemd.services.tailscale-derper.restartTriggers = [ config.secrets.derp-mesh-key.file ];
    systemd.services.tailscale-derper.serviceConfig = {
      LoadCredential = [ "mesh-key:${config.secrets.derp-mesh-key.path}" ];
      ExecStart = mkForce (
        concatStringsSep " " [
          (getExe' cfg.package "derper")
          "-a :${toString cfg.port}"
          "-c /var/lib/derper/derper.key"
          "-hostname=${domain}"
          "-stun-port ${toString cfg.stunPort}"
          "-verify-clients"
          "-mesh-psk-file=%d/mesh-key"
          "-mesh-with=${concatStringsSep "," peers}"
        ]
      );
    };

    # the proxy writes each response chunk as it arrives. a DERP connection
    # that carries nothing either way for an hour is closed
    services.upstreamer.virtualHosts.${domain}.proxy = {
      to = "http://127.0.0.1:${toString cfg.port}";
      timeouts.tunnelIdle = "3600s";
    };
  };
}
