{
  metadata = {
    hostname = "altar";
    class = "darwin";
    type = "dev-server";
    architecture = "aarch64-darwin";
    admin = true;
    address = "100.114.89.75";
    # its disk runs close to full, so phoebe pages under 15 GB free instead
    # of 50, and says nothing of a disk that would fill up within the day
    phoebe = {
      minDiskFree = 0.03;
      mute = [ "DiskFillingFast" ];
    };
  };

  module =
    { config, pkgs, ... }:
    {
      users.users.r3dlust = {
        home = "/Users/r3dlust";
        isMainUser = true;
        shell = pkgs.nushell;
        authorizedKey = config.secrets.ssh-main-altar.path;
      };
      home-manager.users.r3dlust = { };
    };
}
