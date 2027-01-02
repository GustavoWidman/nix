{
  unit = "idunn.service";
  probes = [
    {
      kind = "http";
      target = "https://lab.tail4a3ea.ts.net:45736/healthz";
    }
  ];
}
