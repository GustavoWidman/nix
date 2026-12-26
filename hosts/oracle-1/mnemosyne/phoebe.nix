{
  unit = "mnemosyne.service";
  probes = [
    {
      kind = "http";
      target = "https://oracle-1.tail4a3ea.ts.net:45732/healthz";
    }
    {
      kind = "http";
      target = "https://mnem.r3dlust.com/healthz";
    }
    {
      kind = "http";
      target = "https://mnemosyne.r3dlust.com/healthz";
    }
  ];
}
