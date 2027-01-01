{
  config,
  epitaph,
  lib,
  ...
}:
{
  # the machine runs epitaph. each generation in the boot menu has one try: if
  # its first boot isn't confirmed within five minutes, the machine resets and
  # starts the generation before it.
  imports = [ epitaph.nixosModules.default ];

  # a deploy that brings another kernel starts it a few seconds after the switch,
  # while the services run. programs and their connections see a pause.
  boot.epitaph.nextKernelOnSwitch = true;

  # good means reachable: the default asks for the network and sshd, this adds
  # the tailnet and the daemon that deploys the next generation. they decide
  # only about a new boot or kernel: neither being down later is a reason to
  # restart.
  boot.epitaph.confirm = lib.mkAfter ''
    ${lib.getExe config.services.tailscale.package} status --peers=false > /dev/null
    systemctl is-active --quiet coeusd.service
  '';
}
