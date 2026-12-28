{
  config,
  lib,
  pkgs,
  ...
}:

let
  user = config.users.users.r3dlust;

  # Case-sensitive APFS volume in the boot container, created once with
  # `diskutil apfs addVolume disk3 APFSX Dev -nomount`.
  volumeUUID = "7790E6B2-A11E-48A2-AAE2-AAA5DC3725CD";
  mountPoint = "${user.home}/GitHub";

  # folders of the home directory that builds and agents fill with files. on
  # the Dev volume they skip the event journal, and kache can share files with
  # the builds in them.
  homeFolders = [
    "bun"
    "cache"
    "cargo"
    "claude"
    "local"
    "t3"
  ];

  diskutil = "/usr/sbin/diskutil";

  setupVolume = pkgs.writeShellScript "setup-dev-volume" ''
    set -euo pipefail
    PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.findutils
        pkgs.gnugrep
      ]
    }:/usr/bin:/usr/sbin:/bin:/sbin

    uuid=${volumeUUID}
    mount_point=${lib.escapeShellArg mountPoint}
    fstab_line="UUID=$uuid $mount_point apfs rw,noatime,nobrowse,owners"

    volume_info() {
      ${diskutil} info -plist "$uuid" | /usr/bin/plutil -extract "$1" raw -o - - 2>/dev/null || true
    }

    mount_volume() {
      ${diskutil} mount -mountPoint "$mount_point" "$uuid" >/dev/null
    }

    if ! ${diskutil} info "$uuid" >/dev/null 2>&1; then
      echo "warning: APFS volume $uuid not found, $mount_point stays on the system volume" >&2
      exit 0
    fi

    # diskarbitrationd mounts the volume from fstab at boot.
    touch /etc/fstab
    if ! grep -qxF "$fstab_line" /etc/fstab; then
      { grep -vi "^UUID=$uuid " /etc/fstab || true; echo "$fstab_line"; } > /etc/fstab.new
      cat /etc/fstab.new > /etc/fstab
      rm /etc/fstab.new
    fi

    # The directory under the mount point stays root-owned, so nothing lands on
    # the system volume while the volume is unmounted.
    mkdir -p "$mount_point"
    current=$(volume_info MountPoint)
    if [ "$current" != "$mount_point" ]; then
      if [ -n "$current" ]; then
        ${diskutil} unmount "$uuid" >/dev/null
      fi
      mount_volume
    fi
    if [ "$(volume_info MountPoint)" != "$mount_point" ]; then
      echo "error: APFS volume $uuid did not mount at $mount_point" >&2
      exit 1
    fi

    if [ "$(volume_info GlobalPermissionsEnabled)" != "true" ]; then
      ${diskutil} enableOwnership "$uuid" >/dev/null
    fi
    chown ${user.name}:staff "$mount_point"

    # fseventsd reads no_log when a volume mounts and then keeps no event
    # journal for it, so the volume is remounted once after creating it.
    if [ ! -e "$mount_point/.fseventsd/no_log" ]; then
      mkdir -p "$mount_point/.fseventsd"
      touch "$mount_point/.fseventsd/no_log"
      ${diskutil} unmount "$uuid" >/dev/null
      mount_volume
      find "$mount_point/.fseventsd" -mindepth 1 ! -name no_log -delete
    fi

    # their names on the volume have no dot, so nothing that looks for `.claude`
    # or `.cargo` in the parents of a worktree finds these. a folder that is
    # still a directory in the home directory holds data and stays there.
    for name in ${lib.escapeShellArgs homeFolders}; do
      link=${lib.escapeShellArg user.home}/.$name
      if [ ! -e "$link" ] && [ ! -L "$link" ]; then
        install -d -o ${user.name} -g staff -m 700 "$mount_point/.home" "$mount_point/.home/$name"
        ln -s "$mount_point/.home/$name" "$link"
        chown -h ${user.name}:staff "$link"
      elif [ ! -L "$link" ]; then
        echo "warning: $link is a directory outside the Dev volume" >&2
      fi
    done

    touch "$mount_point/.metadata_never_index"
    if ! /usr/bin/mdutil -s "$mount_point" | grep -q 'Indexing disabled'; then
      /usr/bin/mdutil -i off "$mount_point" >/dev/null
    fi
  '';

  # Nothing on altar replays event history (Spotlight is off in headless.nix,
  # and there are no Time Machine backups), so the Data volume keeps no event
  # journal: worktree builds and /private/tmp churn would only fill it with
  # files. Live FSEvents streams still deliver events for a volume without a
  # journal. fsevents.nix deals with the memory fseventsd itself leaks.
  disableDataJournal = pkgs.writeShellScript "disable-data-fsevents-journal" ''
    set -euo pipefail
    PATH=/usr/bin:/usr/sbin:/bin:/sbin

    journal=/System/Volumes/Data/.fseventsd
    if [ -e "$journal/no_log" ]; then
      exit 0
    fi
    echo "disabling the event journal on the Data volume..." >&2
    mkdir -p "$journal"
    touch "$journal/no_log"

    # The Data volume cannot be remounted, so fseventsd restarts to read
    # no_log. It answers SIGTERM by writing out its in-memory journal, paging
    # all of it back in from swap; SIGKILL drops it instead.
    killall -KILL fseventsd 2>/dev/null || true

    # launchd starts fseventsd again on demand, and the new instance prunes
    # part of the old journal while this deletes the rest, so files can vanish
    # under find.
    for _ in $(seq 1 30); do
      if pgrep -x fseventsd >/dev/null; then
        break
      fi
      sleep 1
    done
    find "$journal" -mindepth 1 -maxdepth 1 -type f ! -name no_log ! -name fseventsd-uuid -delete 2>/dev/null || true
  '';
in
{
  # Runs before launchd agents reload, so kache only starts once its store is
  # on the volume.
  system.activationScripts.preActivation.text = lib.mkAfter ''
    echo "setting up the Dev volume at ${mountPoint}..." >&2
    ${setupVolume} || echo "warning: Dev volume setup failed" >&2
    ${disableDataJournal} || echo "warning: disabling the Data volume event journal failed" >&2
  '';

  # kache restores artifacts into target directories with reflinks and
  # hardlinks, which only work within one volume.
  services.kache.settings.cache = {
    local_store = "${mountPoint}/.kache";
    # nearly every hit is on a result of the last few hours, so a smaller store than usual finds
    # almost as much, and this disk runs close to full
    local_max_size = lib.mkForce "30G";
  };
}
