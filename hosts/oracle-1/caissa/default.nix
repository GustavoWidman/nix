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
    # caissa's server, proxied on the same host at /relay/* for games against a friend and at
    # /sync/v1 for sync, whose accounts need an invite from `caissa-admin invite create`
    server = {
      enable = true;
      sync.signup = "invite";
    };
  };
}
