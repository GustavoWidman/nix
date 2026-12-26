# every machine resolves names with a dnsproxy of its own on loopback, which
# modules/linux/dns.nix and modules/macos/dns.nix run
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    concatStrings
    mapAttrsToList
    mkOption
    types
    ;

  hosts = pkgs.writeText "dnsproxy-hosts" (
    concatStrings (mapAttrsToList (name: address: "${address} ${name}\n") config.dns.hosts)
  );
in
{
  options.dns = {
    hosts = mkOption {
      type = types.attrsOf types.str;
      default = { };
      example = {
        "memory.example.com" = "100.101.102.103";
      };
      description = ''
        Names this machine resolves to these addresses whatever public dns says, such as a
        public site it reaches over the tailnet.
      '';
    };

    arguments = mkOption {
      type = types.listOf types.str;
      internal = true;
      readOnly = true;
      description = "What dnsproxy runs with.";
    };
  };

  config = {
    # naming a hosts file turns off the one dnsproxy reads on its own
    dns.arguments = [
      "--config-path=${./config.yaml}"
      "--hosts-files=/etc/hosts"
      "--hosts-files=${hosts}"
    ];

    networking.search = [
      "tail4a3ea.ts.net"
      "tailfae4d.ts.net"
      "tailnet.camelsec.com"
      "n.b"
    ];
  };
}
