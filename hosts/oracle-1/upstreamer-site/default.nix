{ lib, upstreamer-site, ... }:

let
  domains = [
    "upstreamer.r3dlust.com"
    "upstreamer.guswid.com"
  ];
in
{
  imports = [ upstreamer-site.nixosModules.default ];

  # The landing page, docs, playground and installer of upstreamer, as static
  # files with the routes the package generates.
  services.upstreamer-site = {
    enable = true;
    inherit domains;
  };

  # Not behind cloudflare's proxy, so that a visitor's connection, http/3
  # included, is one with upstreamer. The front page says so.
  cloudflare.dns = lib.genAttrs domains (_: {
    a = { };
  });
}
