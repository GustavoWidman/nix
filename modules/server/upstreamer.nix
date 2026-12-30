# upstreamer, the reverse proxy and static file server of every server: a
# host turns it on with services.upstreamer.enable, and the files that run a
# site add its services.upstreamer.virtualHosts. a tls host gets an acme
# certificate named after it, ordered with security.acme.defaults from
# modules/server/acme, and is answered with a self-signed one until it is
# issued.
#
# every site writes an access log under /var/log/upstreamer, rotated daily,
# as caddy's did; a site can still turn its own off.
#
# every host upstreamer keeps https-only (tls on, the http redirect in effect)
# sends hsts with a max-age of one day rather than the module's year, so a
# host that turns out to need plain http again drops out of browsers' lists by
# the next day. without this line those hosts send the module's year.
#
# upstreamer's own metrics are on port 45735, which every phoebe node scrapes at
# the machine's tailnet address (hosts/<host>/upstreamer/phoebe.nix names the
# same port). the firewall opens it on tailscale0 alone. it listens on every
# interface since the tailnet address doesn't exist until tailscaled is up, and
# a proxy that can't bind one of its addresses doesn't start.
{
  config,
  lib,
  upstreamer,
  ...
}:
let
  cfg = config.services.upstreamer;
  metricsPort = 45735;
in
{
  imports = [ upstreamer.nixosModules.default ];

  options.services.upstreamer.virtualHosts = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { config, ... }:
        {
          config.accessLog.enable = lib.mkDefault true;
          config.tls.hsts = lib.mkIf (
            config.tls.enable && config.tls.redirectHttp && config.listen == [ ]
          ) (lib.mkDefault { maxAge = 86400; });
        }
      )
    );
  };

  config = lib.mkIf cfg.enable {
    services.upstreamer.metrics = {
      enable = true;
      listen = [ "0.0.0.0:${toString metricsPort}" ];
    };

    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ metricsPort ];
  };
}
