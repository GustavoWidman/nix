# one memory for every agent on every machine. my machines reach it over the
# tailnet by any of its addresses: this one's port 45732, in plain http, which
# wireguard encrypts, or in https, and the two public names, which
# modules/dev/mnemosyne.nix resolves to the tailnet.
#
# everyone else finds the public names in dns and gets nothing there but a way
# to ask. https://mnemosyne.r3dlust.com, the dashboard, sends a browser to the
# tailnet address and back to sign it in. https://mnem.r3dlust.com, the api, is
# where claude's connector asks to be let in, which someone on the tailnet
# answers.
{
  config,
  lib,
  mnemosyne,
  ...
}:
let
  dashboard = "mnemosyne.r3dlust.com";
  api = "mnem.r3dlust.com";
  loopback = "127.0.0.1";
  port = config.services.mnemosyne.port;

  # all a stranger can do there is ask to be let in, and this often is plenty
  asking = {
    when.path = [
      "/auth/*"
      "/oauth/*"
    ];
    limit = {
      rate = "5/s";
      burst = 50;
    };
  };
in
{
  imports = [ mnemosyne.nixosModules.default ];

  services.mnemosyne = {
    enable = true;
    addresses = [
      config.metadata.address
      loopback
    ];
    certificate = config.tailscale.certificate.paths;
    timeZone = config.time.timeZone;

    # the tailnet policy grants this to the fleet and to my own devices. ci's
    # runners join the tailnet too, and don't have it
    access = "tailnet";
    tailnetCapability = "r3dlust.com/cap/mnemosyne";

    # upstreamer always puts the address that connected to it last in
    # X-Forwarded-For, cloudflare's included, so a visitor can't pose as a
    # machine of the tailnet
    proxies = [ loopback ];
    publicUrl = "https://${dashboard}";
    mcpUrl = "https://${api}";
    tailnetUrl = "https://${config.networking.hostName}.tail4a3ea.ts.net:${toString port}";
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];

  # not behind cloudflare, which would read every memory on its way
  cloudflare.dns = {
    ${dashboard}.a = { };
    ${api}.a = { };
  };

  services.upstreamer.virtualHosts = {
    ${dashboard}.routes = [
      asking
      { proxy.to = "http://${loopback}:${toString port}"; }
    ];
    ${api}.routes = [
      asking
      {
        when.path = "/";
        redirect = {
          to = "https://${dashboard}/";
          status = 302;
        };
      }
      { proxy.to = "http://${loopback}:${toString port}"; }
    ];
  };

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
