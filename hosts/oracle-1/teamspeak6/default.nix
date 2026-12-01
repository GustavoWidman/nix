{ lib, pkgs, ... }:
let
  dataDir = "/var/lib/teamspeak6";
  voicePort = 9987;
  fileTransferPort = 30033;

  # Publish TeamSpeak only through the secondary OCI address.
  bindAddress = "10.0.0.200";
in
{
  virtualisation.podman.enable = true;
  virtualisation.oci-containers.backend = "podman";
  virtualisation.oci-containers.containers.teamspeak6 = {
    # Every TeamSpeak 6 build carries a default license that expires on a
    # fixed date. At that moment the server logs "licence expired, shutting
    # down!" and exits 0, and an expired build refuses to start again.
    # TeamSpeak publishes the next build weeks before the current one
    # expires, so the container follows `latest` and pulls it on every start.
    image = "docker.io/teamspeaksystems/teamspeak6-server:latest";
    pull = "newer";
    autoStart = true;
    ports = [
      "${bindAddress}:${toString voicePort}:${toString voicePort}/udp"
      "${bindAddress}:${toString fileTransferPort}:${toString fileTransferPort}/tcp"
    ];
    volumes = [ "${dataDir}:/var/tsserver" ];
    environment = {
      TSSERVER_LICENSE_ACCEPTED = "accept";
      TSSERVER_DEFAULT_PORT = toString voicePort;
      TSSERVER_FILE_TRANSFER_PORT = toString fileTransferPort;
    };
  };

  systemd.tmpfiles.rules = [ "d ${dataDir} 0750 9987 9987 -" ];
  systemd.services.podman-teamspeak6 = {
    preStart = lib.mkAfter ''
      ${pkgs.coreutils}/bin/chown -R 9987:9987 ${dataDir}
    '';
    # the clean exit at license expiry restarts into the newer build
    serviceConfig.Restart = lib.mkForce "always";
  };

  networking.firewall.allowedUDPPorts = [ voicePort ];
  networking.firewall.allowedTCPPorts = [ fileTransferPort ];
}
