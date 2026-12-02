{
  metadata = {
    hostname = "oracle-1";
    class = "nixos";
    type = "server";
    architecture = "aarch64-linux";
    address = "100.84.113.80";
  };

  module =
    { config, ... }:
    {
      secrets.password.file = ./password.age;
      users.users.r3dlust.authorizedKey = config.secrets.ssh-oracle-oracle-1.path;

      time.timeZone = "America/Sao_Paulo";

      # opens tcp 80 and 443 and udp 443 for its virtual hosts
      services.upstreamer.enable = true;

      # the sites here sit behind cloudflare's proxy, so a request from cloudflare's ranges
      # names its visitor in CF-Connecting-IP; logs and per-client limits see that visitor
      services.upstreamer.trustedProxies = {
        from = [ "cloudflare" ];
        header = "CF-Connecting-IP";
      };

      tailscale.exit-node = true;

      # a peer relay; oracle's 1:1 NAT keeps the public address off the VNIC, and
      # the subnet's security list must let UDP 41642 in
      tailscale.relay = {
        port = 41642;
        address = config.cloudflare.address.ipv4;
      };
    };
}
