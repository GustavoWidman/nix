# idunn renews the apps sideloaded on my phone before they expire. lab does it at
# home, and over the tailnet wherever else the phone has wi-fi. the dashboard is
# https://lab.tail4a3ea.ts.net:45736.
{
  config,
  idunn,
  lib,
  ...
}:
let
  cfg = config.services.idunn;
in
{
  imports = [ idunn.nixosModules.default ];

  # what makes lab a computer the phone trusts
  secrets.idunn-pairing = {
    file = ./pairing.age;
    mode = "400";
  };
  # the key that the phone's notifications are subscribed to
  secrets.idunn-vapid = {
    file = ./vapid.age;
    mode = "400";
  };

  services.idunn = {
    enable = true;
    phone = "phone-gustavo";
    addresses = [ config.metadata.address ];
    certificate = config.tailscale.certificate.paths;
    pairingFile = config.secrets.idunn-pairing.path;
    vapidFile = config.secrets.idunn-vapid.path;
    # my devices, as in hosts/lab/taproot
    allow = [
      "node:nq9kwhTtbf11CNTRL" # phone-gustavo
      "node:nKyFykCKS821CNTRL" # altar
      "node:nKhSFUJHxn11CNTRL" # laptop-mac
      "node:nCDFhHeGR411CNTRL" # desktop-nixos
      "node:ngRnRk3HJE11CNTRL" # desktop-windows
    ];
  };

  networking.firewall.interfaces = {
    tailscale0.allowedTCPPorts = [ cfg.port ];
    # the phone pairs over the lan, where it finds idunn by mdns
    lan0 = {
      allowedTCPPorts = [ cfg.pairingPort ];
      allowedUDPPorts = [ 5353 ];
    };
  };

  # the tailnet address exists only once tailscaled has brought tailscale0 up,
  # seconds after tailscaled itself starts. a switch that restarts tailscaled
  # starts idunn in that gap, and a bind that fails fails the switch. `tailscale
  # wait` runs outside of the service's sandbox.
  systemd.services.idunn.serviceConfig.ExecStartPre = [
    "+${lib.getExe config.services.tailscale.package} wait"
  ];

  # being listed is what lets idunn's dynamic user read the certificate
  tailscale.certificate = {
    enable = true;
    reloadServices = [ "idunn" ];
  };
}
