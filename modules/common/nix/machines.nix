{
  config,
  self,
  keys,
  lib,
  ...
}:
let
  inherit (lib)
    concatStringsSep
    attrsToList
    filter
    length
    mapAttrs
    ;

  machinesList =
    self.machineMetadata
    |> attrsToList
    |> filter (
      { name, value }: (name != config.networking.hostName) && (length value.build-architectures > 0)
    )
    |> map (
      { name, value }:
      let
        systems = concatStringsSep "," value.build-architectures;
        key = config.secrets.ssh-misc-build.path;
        features = concatStringsSep "," [
          "benchmark"
          "big-parallel"
          "kvm"
          "nixos-test"
        ];
      in
      # the tailnet name, not the bare one: root's ssh config includes the
      # same host aliases as every other user's, and those point some bare
      # names (oracle-1, oracle-2) at public addresses no known_hosts file
      # lists. no alias matches the tailnet name, so ssh goes over the tailnet
      # and checks the host key programs.ssh.knownHosts gives below.
      "ssh-ng://build@${name}.tail4a3ea.ts.net ${systems} ${key} 20 1 ${features} - -"
    );
in
{
  environment.etc."nix/machines".text = concatStringsSep "\n" machinesList;

  # the nix daemon reaches the builders above as root, so it has to know their
  # host keys without asking
  programs.ssh.knownHosts =
    self.machineMetadata
    |> mapAttrs (
      name: _: {
        hostNames = [
          name
          "${name}.tail4a3ea.ts.net"
        ];
        publicKey = keys.${name};
      }
    );
}
