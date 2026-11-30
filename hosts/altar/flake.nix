{
  metadata = {
    hostname = "altar";
    class = "darwin";
    type = "dev-server";
    architecture = "aarch64-darwin";
    admin = true;
    address = "100.114.89.75";
    build-architectures = [ "aarch64-darwin" ];
    # its disk runs close to full, so phoebe's disk alerts stay off
    phoebe.mute = [
      "DiskAlmostFull"
      "DiskFillingFast"
    ];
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

      system.stateVersion = 7;
    };
}
