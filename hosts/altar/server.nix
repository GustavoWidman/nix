{
  power = {
    sleep = {
      computer = "never";
      display = "never";
    };
    restartAfterPowerFailure = true;
    restartAfterFreeze = true;
  };
  system.defaults.screensaver.askForPassword = false;

  networking.wakeOnLan.enable = true;

  # altar is wired to its built-in port. without its own entry it takes the
  # router's resolver and search domain, and bare tailnet names like `lab`
  # stop resolving. the shared list in modules/macos/dns.nix leaves it out
  # because nix-darwin matches names as substrings of the service list: a mac
  # with only an "Ethernet Adapter (enN)" would fail its activation on it.
  networking.knownNetworkServices = [ "Ethernet" ];

  services.openssh = {
    enable = true;
    # macOS sshd only sets the stock PATH, and nushell does not extend it
    # for non-interactive commands, so remote deploys would not find nix.
    extraConfig = ''
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      SetEnv PATH=/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
    '';
  };
}
