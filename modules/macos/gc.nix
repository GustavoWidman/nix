{
  config,
  lib,
  pkgs,
  ...
}:
let
  launcher = lib.escapeShellArg config.services.coeus.launcher;
  clean = "${lib.getExe pkgs.nh} clean all";
in
{
  # nix-darwin's programs.nh.clean requires nix.enable, which Determinate turns off.
  #
  # macos refuses, even to root, changes inside a notarized app bundle unless
  # the responsible program has App Management or Full Disk Access, and nix
  # stops collecting at the first path it cannot delete. coeus-launcher holds
  # that grant; until coeusd installs it, nh starts without one
  launchd.daemons.nh-clean.serviceConfig = {
    ProgramArguments = [
      "/bin/sh"
      "-c"
      "/bin/wait4path /nix/store && if [ -x ${launcher} ]; then exec ${launcher} ${clean}; fi; exec ${clean}"
    ];

    EnvironmentVariables = {
      PATH = "/usr/bin:/bin:/usr/sbin:/sbin:/nix/var/nix/profiles/default/bin";
    };

    StartCalendarInterval = [
      {
        Weekday = 0;
        Hour = 3;
        Minute = 0;
      }
    ];
    StandardOutPath = "/var/log/nh-clean.log";
    StandardErrorPath = "/var/log/nh-clean.error.log";
    RunAtLoad = false;
    LowPriorityIO = true;
    ProcessType = "Background";
  };
}
