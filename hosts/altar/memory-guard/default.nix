# kills the largest command of an agent when it drives altar into swap faster
# than macOS can cope with. without it, one such command ends the login session
# and every agent in it.
{ lib, pkgs, ... }:

{
  # a daemon rather than an agent of the session, which it has to outlive. it
  # runs as the user whose agents it watches, and can kill nothing else.
  launchd.daemons.memory-guard = {
    command = "${lib.getExe pkgs.python313} -I ${./guard.py}";

    serviceConfig = {
      UserName = "r3dlust";
      KeepAlive = true;
      # it has to get its turn while everything else fights for one
      ProcessType = "Interactive";
      Nice = -10;
      StandardOutPath = "/var/log/memory-guard.log";
      StandardErrorPath = "/var/log/memory-guard.log";
    };
  };
}
