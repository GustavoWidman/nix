# upstreamer's static files, with no unit of their own
{
  probes = [
    {
      kind = "http";
      target = "https://caissa.r3dlust.com";
    }
    {
      kind = "http";
      target = "https://caissa.r3dlust.com/relay/health";
    }
  ];
}
