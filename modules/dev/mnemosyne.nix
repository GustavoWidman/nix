# `mnem`, which agents read and write their shared memory with. the server is
# hosts/oracle-1/mnemosyne
{
  lib,
  mnemosyne,
  pkgs,
  ...
}:
{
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
