# the keeper of every bridge: `bifrost open` on any machine of the fleet asks it
# for a public name, and requests for that name come in here, on 443, and leave
# for the machine over the tailnet.
#
# the names under tailnet.bifrost.r3dlust.com lead to this machine's tailnet
# address. a device of the tailnet comes in with its own address there, which is
# how `bifrost open --tailscale` knows it.
{ config, lib, ... }:
let
  zone = "bifrost.r3dlust.com";
  tailnetZone = "tailnet.${zone}";
  keeper = "http://127.0.0.1:${toString config.services.bifrostd.proxyPort}";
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
    ${zone}.a = { };
    "*.${zone}".a = { };
    "*.${tailnetZone}".a.addresses = [ config.metadata.address ];
  };

  services.upstreamer.virtualHosts =
    lib.genAttrs' [ zone tailnetZone ] (
      domain:
      lib.nameValuePair "*.${domain}" {
        # logrotate takes a * in a log's name for a pattern. the first host's
        # would match the second's log too, and a log listed twice is an error
        accessLog.path = "/var/log/upstreamer/access-_.${domain}.log";
        tls.acmeCert = domain;
        proxy.to = keeper;
      }
    )
    // {
      # the page the keeper has under its own name, where people look for it
      ${zone} = {
        tls.acmeCert = zone;
        proxy = {
          to = keeper;
          headers.Host = "bifrost.${zone}";
        };
      };
    };
}
