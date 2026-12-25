# t3 code on altar as the fleet's responder. every node's alertmanager posts
# page alerts to a webhook task of t3's, `phoebe: handle outages`, which starts
# a thread that works on the outage. the task holds the prompt, and with it
# what the thread may do on its own. the webhook's url is all it takes to start
# one, so it is a secret, ../../server/phoebe/responder-url.age.
{
  config,
  isDarwin,
  lib,
  ...
}:
let
  isNode = lib.elem config.networking.hostName lib.phoebeFleet.nodes;
  bin = "/run/current-system/sw/bin";
in
{
  secrets.phoebe-responder-url = lib.mkIf isNode {
    file = ../../server/phoebe/responder-url.age;
    owner = lib.mkIf isDarwin "_phoebe";
  };

  services.phoebe.alerting.receivers = lib.mkIf isNode {
    responder = {
      urlFile = config.secrets.phoebe-responder-url.path;
      severities = [ "page" ];
    };
  };
}
// lib.optionalAttrs (!isDarwin) {
  # the url reaches alertmanager as a credential, read when it starts
  systemd.services.alertmanager.restartTriggers = lib.mkIf isNode [
    config.secrets.phoebe-responder-url.file
  ];

  # the thread logs in as r3dlust, with nobody there to type a password. it
  # can start and stop units and drop old journals; `coeus rollback` and
  # `coeus reboot` need no root of their own.
  security.sudo.extraRules = lib.mkIf isNode [
    {
      users = [ "r3dlust" ];
      commands =
        map
          (command: {
            inherit command;
            options = [ "NOPASSWD" ];
          })
          [
            "${bin}/systemctl start *"
            "${bin}/systemctl stop *"
            "${bin}/systemctl restart *"
            "${bin}/systemctl reset-failed *"
            "${bin}/journalctl --vacuum-size *"
          ];
    }
  ];
}
