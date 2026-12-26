# a copy of every memory oracle-1 serves, taken hourly over the tailnet. each
# day keeps its last one, for 30 days, and `mnem import` reads it back into an
# empty server.
{
  config,
  lib,
  mnemosyne,
  pkgs,
  ...
}:
let
  state = "/var/lib/mnemosyne-backup";
  url = "http://${lib.fleet.oracle-1.address}:45732";
  mnem = lib.getExe' mnemosyne.packages.${pkgs.stdenv.hostPlatform.system}.default "mnem";

  backup = pkgs.writeShellScript "mnemosyne-backup" ''
    set -euo pipefail
    umask 077
    PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.curl
        pkgs.findutils
        pkgs.jq
      ]
    }

    install -d -m 0755 ${state} ${state}/metrics
    install -d -m 0700 ${state}/copies
    cd ${state}/copies

    banks=$(curl -sSf --max-time 30 ${url}/v1/banks | jq -r '.[].name')
    for bank in $banks; do
      copy="$bank-$(date +%F).json"
      MNEMOSYNE_URL=${url} MNEMOSYNE_BANK=$bank ${mnem} export ".$bank.new" > /dev/null
      mv -f ".$bank.new" "$copy"
    done
    find . -name '*.json' -mtime +30 -delete

    # phoebe pages once this stands still
    gauge=${state}/metrics/mnemosyne-backup.prom
    printf 'mnemosyne_backup_timestamp_seconds %s\n' "$(date +%s)" > "$gauge.new"
    chmod 0644 "$gauge.new"
    mv -f "$gauge.new" "$gauge"
  '';
in
{
  launchd.daemons.mnemosyne-backup.serviceConfig = {
    ProgramArguments = [
      "/bin/sh"
      "-c"
      "/bin/wait4path /nix/store && exec ${backup}"
    ];
    StartInterval = 60 * 60;
    # again every minute after a copy that failed, until one works
    KeepAlive.SuccessfulExit = false;
    ThrottleInterval = 60;
    ProcessType = "Background";
    LowPriorityIO = true;
    StandardErrorPath = "/var/log/mnemosyne-backup.log";
  };

  services.phoebe.textfileDirectories = [ "${state}/metrics" ];
}
