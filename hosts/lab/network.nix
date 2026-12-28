# the router knows lab by this address, which is not the card's own
{
  systemd.network.links."10-lan" = {
    matchConfig.Driver = "igc";
    linkConfig = {
      Name = "lan0";
      MACAddress = "bc:24:11:f6:86:cb";
    };
  };
}
