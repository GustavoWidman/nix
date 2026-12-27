# `bifrost open PORT` makes a port of this machine public for two days at most,
# under preview.r3dlust.com. hosts/oracle-1/bifrost holds the bridges
{ lib, ... }:
{
  programs.bifrost = {
    enable = true;
    url = "http://${lib.fleet.oracle-1.address}:45733";
  };
}
