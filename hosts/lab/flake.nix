{
  metadata = {
    hostname = "lab";
    class = "nixos";
    type = "dev-server";
    architecture = "x86_64-linux";
    admin = true;
    address = "100.122.90.22";
    build-architectures = [ "x86_64-linux" ];
    # its disk runs close to full, so phoebe's disk alerts stay off
    phoebe.mute = [
      "DiskAlmostFull"
      "DiskFillingFast"
    ];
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
      system.stateVersion = "26.11";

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
