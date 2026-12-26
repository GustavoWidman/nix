{
  unit = "mnemosyne.service";
  probes = [
    {
      kind = "http";
      target = "https://oracle-1.tail4a3ea.ts.net:45732/healthz";
    }
  ];
}
