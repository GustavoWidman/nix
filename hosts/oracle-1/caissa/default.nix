{ caissa, ... }:
let
  domain = "caissa.r3dlust.com";
in
{
  imports = [ caissa.nixosModules.default ];

  cloudflare.dns.${domain}.a.proxied = true;

  # upstreamer serves the built site from its files, with the app shell revalidated on
  # every load so a deploy reaches the clients' service worker
  services.caissa = {
    enable = true;
    virtualHost = domain;
    # the relay for games against a friend, proxied at /relay/* on the same host
    relay.enable = true;
  };
}
