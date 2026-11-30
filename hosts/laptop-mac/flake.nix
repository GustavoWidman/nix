{
  metadata = {
    hostname = "laptop-mac";
    class = "darwin";
    type = "desktop";
    architecture = "aarch64-darwin";
    admin = true;
    address = "100.119.141.104";
    # x86_64-darwin builds run under rosetta
    extra-platforms = [ "x86_64-darwin" ];
  };

  module =
    { config, pkgs, ... }:
    {
      users.users.r3dlust = {
        home = "/Users/r3dlust";
        isMainUser = true;
        shell = pkgs.nushell;
        authorizedKey = config.secrets.ssh-main-laptop.path;
      };
      home-manager.users.r3dlust = { };

      system.stateVersion = 7;

      environment.systemPackages = [ pkgs.libheif ];

      # reaches lab's home network from anywhere
      tailscale.accept-routes = true;
    };
}
