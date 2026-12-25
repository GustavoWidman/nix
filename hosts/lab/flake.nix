{
  metadata = {
    hostname = "lab";
    class = "nixos";
    type = "dev-server";
    architecture = "x86_64-linux";
    admin = true;
    address = "100.122.90.22";
    # its disk runs close to full, so phoebe pages under 15 GB free instead
    # of 50, and says nothing of a disk that would fill up within the day
    phoebe = {
      minDiskFree = 0.03;
      mute = [ "DiskFillingFast" ];
    };
  };

  module =
    { config, ... }:
    {
      secrets.password.file = ./password.age;
      users.users.r3dlust = {
        authorizedKey = config.secrets.ssh-main-lab.path;
        # long jobs started over ssh, such as benchmark campaigns, run under
        # r3dlust's user manager and outlive the session
        linger = true;
      };

      time.timeZone = "America/Sao_Paulo";

      # lab builds only for its own architecture; unset, nix would add
      # i686-linux and the x86_64 microarchitecture levels
      nix.settings.extra-platforms = [ ];

      # prebuilt binaries in users' homes, such as T3's server, run through nix-ld
      programs.nix-ld.enable = true;

      tailscale = {
        exit-node = true;
        advertise-routes = [
          "192.168.101.0/24"
        ];
      };
    };
}
