{
  config,
  epitaph,
  lib,
  ...
}:
{
  imports = [ epitaph.nixosModules.default ];

  # this machine boots epitaph, with nixos beside it in the boot menu. each
  # switch gives epitaph one try: a boot that isn't confirmed within five
  # minutes ends in a reset, and the machine starts nixos from then on.
  boot.epitaph.enable = true;

  # what a confirmed epitaph does after a bad end: a crash, a hang, or a power
  # cut, which looks the same to it.
  #   0: any bad end leads to nixos, which stays until the next switch.
  #   3, the default: epitaph starts again, and the fourth bad end in a row
  #      leads to nixos.
  boot.epitaph.restarts = 0;

  # a deploy that brings another kernel starts it five seconds after the switch,
  # while the services run. programs and their connections see a pause.
  boot.epitaph.nextKernelOnSwitch = true;

  # good means reachable: the default asks for the network and sshd, this adds
  # the tailnet and the daemon that deploys the next generation. they decide
  # only about a new boot: neither being down later is a reason to restart
  boot.epitaph.confirm = lib.mkAfter ''
    if [ -z "''${EPITAPH_CONFIRMED:-}" ]; then
      ${lib.getExe config.services.tailscale.package} status --peers=false > /dev/null
      systemctl is-active --quiet coeusd.service
    fi
  '';
}
