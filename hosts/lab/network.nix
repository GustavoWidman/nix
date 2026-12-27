# the network card keeps the address the router knows lab by, whichever machine lab runs on
{
  systemd.network.links."10-lan" = {
    # igc is the mini pc's card, virtio_net the one of a virtual machine
    matchConfig.Driver = "igc virtio_net";
    linkConfig = {
      Name = "lan0";
      MACAddress = "bc:24:11:f6:86:cb";
    };
  };
}
