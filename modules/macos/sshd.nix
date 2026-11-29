# macOS's own sshd, with the keys macOS makes minus its rsa one: whoever
# factors an rsa host key can answer as this machine to every client that
# trusts it. nix-darwin writes these HostKey lines whether or not remote
# login is on.
{
  # whoever factors an authorized rsa key could log in with it
  services.openssh.extraConfig = ''
    PubkeyAcceptedAlgorithms -ssh-rsa*,rsa-sha2-*
  '';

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
