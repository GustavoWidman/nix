# one memory for every agent on every machine. agents reach it over the
# tailnet in plain http, which wireguard encrypts, and which spares every
# command a tls handshake. the dashboard is the same port over https,
# https://oracle-1.tail4a3ea.ts.net:45732.
{
  config,
  lib,
  mnemosyne,
  ...
}:
{
  imports = [ mnemosyne.nixosModules.default ];

  services.mnemosyne = {
    enable = true;
    addresses = [ config.metadata.address ];
    certificate = config.tailscale.certificate.paths;
    timeZone = config.time.timeZone;

    # the tailnet policy grants this to the fleet and to my own devices. ci's
    # runners join the tailnet too, and don't have it
    access = "tailnet";
    tailnetCapability = "r3dlust.com/cap/mnemosyne";
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ config.services.mnemosyne.port ];

  # the tailnet address exists only once tailscaled has brought tailscale0 up,
  # seconds after tailscaled itself starts. a switch that restarts tailscaled
  # starts mnemosyne in that gap, and a bind that fails fails the switch.
  # `tailscale wait` asks the kernel for its addresses over netlink, which the
  # service's sandbox refuses, so it runs outside of it.
  systemd.services.mnemosyne.serviceConfig.ExecStartPre = [
    "+${lib.getExe config.services.tailscale.package} wait"
  ];

  # being listed is what lets mnemosyne's dynamic user read the certificate
  tailscale.certificate = {
    enable = true;
    reloadServices = [ "mnemosyne" ];
  };
}
