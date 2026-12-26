{
  config,
  lib,
  pkgs,
  ...
}:
{
  launchd.daemons.dnsproxy = {
    command = "${lib.getExe pkgs.dnsproxy} ${lib.escapeShellArgs config.dns.arguments}";
    serviceConfig = {
      KeepAlive = true;
      RunAtLoad = true;
      StandardOutPath = "/var/log/dnsproxy.log";
      StandardErrorPath = "/var/log/dnsproxy.log";
    };
  };

  networking.dns = [ "127.0.0.1" ];
  networking.knownNetworkServices = [
    "Wi-Fi"
    "Thunderbolt Bridge"
    "USB 10/100/1000 LAN"
    "Tailscale"
  ];
}
