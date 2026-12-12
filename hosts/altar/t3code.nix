{ config, lib, ... }:

let
  user = config.users.users.r3dlust;

  app = "/Applications/T3 Code (Nightly).app";
  servicePlist = "${user.home}/Library/LaunchAgents/com.t3tools.t3code.service.plist";
  log = "${user.home}/Library/Logs/t3code-desktop.log";
in
{
  # t3 code runs here as its desktop app, not as `t3 serve` under its own
  # launch agent: only a server the app spawns itself can give agents the
  # app's real browser, so their preview tabs render on altar's display
  # instead of headless. the app installs and updates itself; this agent only
  # starts it at login and again within a minute after it quits or crashes.
  launchd.user.agents.t3code-desktop = {
    script = ''
      app=${lib.escapeShellArg app}

      [ -x "$app/Contents/MacOS/T3 Code (Nightly)" ] || exit 0

      # `t3 service install` hands ~/.t3 to a background `t3 serve`, and the
      # app refuses to start while another server owns that home
      [ -e ${lib.escapeShellArg servicePlist} ] && exit 0

      # macos cuts process names to 16 characters, so this matches the main
      # process by its full command line. the app's server runs the same
      # binary with arguments, and a server left behind by a crashed app must
      # not keep the app from coming back.
      /usr/bin/pgrep -qf '^/Applications/T3 Code \(Nightly\)\.app/Contents/MacOS/T3 Code \(Nightly\)$' && exit 0

      # an update swaps the bundle while the app is down, and the updater
      # relaunches it itself
      /usr/bin/pgrep -qx ShipIt && exit 0

      # launch services runs the app as a job of its own, so reloading this
      # agent on a deploy leaves the app and the agents inside it alone.
      # claude installs to ~/.local/bin, which the login shell's PATH the app
      # reads leaves out.
      exec /usr/bin/open --env "PATH=${user.home}/.local/bin:$PATH" "$app"
    '';

    serviceConfig = {
      RunAtLoad = true;
      StartInterval = 60;
      LimitLoadToSessionType = "Aqua";
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
