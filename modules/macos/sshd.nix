# macOS's own sshd, with the keys macOS makes minus its rsa one: whoever
# factors an rsa host key can answer as this machine to every client that
# trusts it. nix-darwin writes these HostKey lines whether or not remote
# login is on.
{ lib, ... }:
let
  inherit (lib) mkAfter mkMerge;
in
{
  services.openssh.extraConfig = mkMerge [
    # whoever factors an authorized rsa key could log in with it
    ''
      PubkeyAcceptedAlgorithms -ssh-rsa*,rsa-sha2-*
    ''

    # only the tailnet and the mac itself may log in. macOS's firewall goes by
    # app, not by interface, so the port answers everyone and sshd hangs up on
    # the rest before they can authenticate. a Match block takes every line
    # after it, so it goes last
    (mkAfter ''
      Match Address *,!100.64.0.0/10,!fd7a:115c:a1e0::/48,!127.0.0.0/8,!::1/128
        RefuseConnection yes
    '')
  ];

  services.openssh.hostKeys = [
    {
      type = "ecdsa";
      path = "/etc/ssh/ssh_host_ecdsa_key";
    }
    {
      type = "ed25519";
      path = "/etc/ssh/ssh_host_ed25519_key";
    }
  ];
}
