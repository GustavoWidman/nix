# `bifrost open` makes a port or a folder of this machine public under
# bifrost.r3dlust.com, for two days unless told otherwise. hosts/oracle-1/bifrost
# holds the bridges
{ lib, ... }:
{
  programs.bifrost = {
    enable = true;
    url = "http://${lib.fleet.oracle-1.address}:45733";
  };
}
