# the keeper of every bridge: `bifrost open` on any machine of the fleet asks it
# for a public name, and requests for that name come in here, on 443, and leave
# for the machine over the tailnet.
#
# the names under tail.preview.r3dlust.com lead to this machine's tailnet
# address. a device of the tailnet comes in with its own address there, which is
# how `bifrost open --tailscale` knows it.
{ config, lib, ... }:
let
  zone = "preview.r3dlust.com";
  tailnetZone = "tail.${zone}";
in
{
  services.bifrostd = {
    enable = true;
    inherit zone tailnetZone;
    inherit (config.metadata) address;
    allow = [ "tag:fleet" ];
  };

  # not behind cloudflare, whose free certificate stops one level short of these
  # names, and which would hide who is on the tailnet
  cloudflare.dns = {
    "*.${zone}".a = { };
    "*.${tailnetZone}".a.addresses = [ config.metadata.address ];
  };

  services.upstreamer.virtualHosts = lib.genAttrs' [ zone tailnetZone ] (
    domain:
    lib.nameValuePair "*.${domain}" {
      tls.acmeCert = domain;
      proxy.to = "http://127.0.0.1:${toString config.services.bifrostd.proxyPort}";
    }
  );
}
