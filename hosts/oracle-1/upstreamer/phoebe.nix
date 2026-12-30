{
  unit = "upstreamer.service";
  # modules/server/upstreamer.nix serves them there
  metrics.port = 45735;
  # upstreamer finishes the tls handshake itself, before any site's backend is
  # asked, and this name reaches the machine without cloudflare in between
  probes = [
    {
      kind = "tcp";
      target = "derp-1.r3dlust.com:443";
      tls = true;
    }
  ];
}
