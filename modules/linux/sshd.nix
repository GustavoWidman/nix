{ lib, ... }:
let
  inherit (lib) enabled;
in

{
  services.openssh = enabled {
    # nixos' default minus its rsa key: whoever factors an rsa host key can
    # answer as this machine to every client that trusts it.
    hostKeys = [
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
      {
        type = "mldsa44-ed25519";
        path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
      }
    ];

    settings = {
      PasswordAuthentication = false;
      # whoever factors an authorized rsa key could log in with it
      PubkeyAcceptedAlgorithms = "-ssh-rsa*,rsa-sha2-*";
    };
  };
}
