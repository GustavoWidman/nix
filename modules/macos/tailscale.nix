# nix-darwin runs tailscaled but never signs it in. this daemon does, with the
# fleet's auth key, the way services.tailscale.authKeyFile does on nixos: once
# at load, only while tailscaled reports it needs a login, and quietly giving
# up after a few tries. a mac already on the tailnet gets the fleet's settings
# with `tailscale set` instead, as tailscaled-set does on nixos, so a manual
# `tailscale up` that put back tailscale's defaults (its DNS taking over the
# system resolver among them) is undone at the next load.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    escapeShellArgs
    getExe
    getExe'
    mkIf
    ;

  tailscale = getExe' config.services.tailscale.package "tailscale";
  jq = getExe pkgs.jq;
  key = config.secrets.tailscale-key.path;
  log = "/var/log/tailscale-autoconnect.log";

  autoconnect = pkgs.writeShellScript "tailscale-autoconnect" ''
    state() {
      ${tailscale} status --json --peers=false 2>/dev/null | ${jq} -r '.BackendState // empty' 2>/dev/null
    }

    # tailscaled starts alongside this daemon: give it two minutes to answer
    current=
    for ((second = 0; second < 120; second++)); do
      current=$(state)
      [ -n "$current" ] && [ "$current" != NoState ] && break
      sleep 1
    done

    if [ -z "$current" ] || [ "$current" = NoState ]; then
      echo "tailscaled is not answering, nothing to do"
      exit 0
    fi

    if [ "$current" != NeedsLogin ]; then
      if ${tailscale} set ${escapeShellArgs config.tailscale.up-flags}; then
        echo "tailscaled is $current, applied the fleet's settings"
      else
        echo "tailscaled is $current, could not apply the fleet's settings"
      fi
      exit 0
    fi

    # agenix decrypts the key at boot too
    for ((second = 0; second < 120; second++)); do
      [ -r ${key} ] && break
      sleep 1
    done

    # the key and its parameters go in a file of root's own, never on argv
    umask 077
    joining=$(mktemp)
    trap 'rm -f "$joining"' EXIT
    printf '%s%s' "$(tr -d '[:space:]' < ${key})" ${
      escapeShellArgs [ config.tailscale.auth-key-parameters ]
    } > "$joining"

    # an earlier tailscaled may have saved settings of its own, and tailscale
    # up refuses to run unless it repeats every one, so --reset replaces them
    # with the fleet's
    delay=10
    for attempt in 1 2 3 4 5; do
      if ${tailscale} up --reset --auth-key="file:$joining" --timeout=60s ${escapeShellArgs config.tailscale.join-flags}; then
        echo "joined the tailnet"
        exit 0
      fi

      [ "$attempt" = 5 ] || [ "$(state)" != NeedsLogin ] && break
      echo "attempt $attempt failed, retrying in ''${delay}s"
      sleep "$delay"
      delay=$((delay * 2))
    done

    [ "$(state)" = NeedsLogin ] && echo "could not join the tailnet, giving up"
    exit 0
  '';
in
{
  launchd.daemons.tailscale-autoconnect = mkIf config.services.tailscale.enable {
    command = "${autoconnect}";
    serviceConfig = {
      RunAtLoad = true;
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
