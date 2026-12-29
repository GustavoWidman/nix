# kills the largest command of an agent when it drives altar into swap faster
# than macOS can cope with. without it, one such command ends the login session
# and every agent in it.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  user = config.users.users.r3dlust;
  # launchd opens it as the user, who cannot create files in /var/log
  log = "${user.home}/Library/Logs/memory-guard.log";
in
{
  # a daemon rather than an agent of the session, which it has to outlive. it
  # runs as the user whose agents it watches, and can kill nothing else.
  launchd.daemons.memory-guard = {
    command = "${lib.getExe pkgs.python313} -I ${./guard.py}";

    serviceConfig = {
      UserName = user.name;
      KeepAlive = true;
      # it has to get its turn while everything else fights for one
      ProcessType = "Interactive";
      Nice = -10;
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
