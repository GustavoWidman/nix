{
  unit = "upstreamer.service";
  # upstreamer finishes the tls handshake itself, before any site's backend is
  # asked, and this name reaches the machine without cloudflare in between
  probes = [
    {
      kind = "tcp";
      target = "derp-2.r3dlust.com:443";
      tls = true;
    }
  ];
}
