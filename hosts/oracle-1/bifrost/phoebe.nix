{
  unit = "bifrostd.service";
  probes = [
    {
      kind = "http";
      target = "http://100.84.113.80:45733/healthz";
    }
    # through the proxy, the certificate and the keeper's own upstreamer
    {
      kind = "http";
      target = "https://bifrost.preview.r3dlust.com";
    }
  ];
}
