# `mnem`, which agents read and write their shared memory with. the server is
# hosts/oracle-1/mnemosyne
{
  lib,
  mnemosyne,
  pkgs,
  ...
}:
{
  # over the tailnet the server knows which machine asks, and lets it in. the
  # public address these names have for everyone else asks for a sign-in
  dns.hosts = {
    "mnem.r3dlust.com" = lib.fleet.oracle-1.address;
    "mnemosyne.r3dlust.com" = lib.fleet.oracle-1.address;
  };

  environment.systemPackages = [
    mnemosyne.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  home-manager.sharedModules = [
    {
      # a file and not a variable, since agents also start outside of a shell.
      # it holds the address, so that no command waits for a name to resolve
      xdg.configFile."mnemosyne/config.toml".source = (pkgs.formats.toml { }).generate "mnemosyne.toml" {
        url = "http://${lib.fleet.oracle-1.address}:45732";
      };
    }
  ];
}
