# the user other machines' nix daemons log in as to send this machine their
# builds, over ssh-ng with the key in modules/common/ssh/misc/build.age.
# modules/common/nix/machines.nix lists the machines this module reaches, the
# nixos servers and dev-servers, as every other machine's remote builders.
{ config, ... }:
{
  users.users.build = {
    hashedPasswordFile = config.secrets.password.path;
    authorizedKey = config.secrets.ssh-misc-build.path;
    home = "/var/lib/build";
    isNormalUser = true;
    extraGroups = [ "build" ];
  };
  users.groups.build = { };

  # the daemon takes the paths a build sends only from a trusted user
  nix.settings.trusted-users = [ "@build" ];
}
