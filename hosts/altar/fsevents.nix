_:

{
  # fseventsd (macOS 27.2) frees delivered events in passes over a hash table,
  # and counts the slots it has swept in 32 bits without wrapping. At 2^32, or
  # 8,388,608 passes, the sweep ends for good and every later event stays in
  # memory, gigabytes a day under constant builds. Doubling the table resets the
  # count, but the table stops growing at 262,144 slots, which a busy machine
  # reaches. Only a new process frees again. A healthy one stays under 100 MB.
  #
  # A restart is not free: no stream gets events for some seconds. Apple's own
  # programs then reconnect and are told to rescan, but Node's fs.watch gets
  # nothing more until the program opens its watchers again.
  launchd.daemons.fseventsd-guard = {
    script = ''
      limit=$((512 * 1024 * 1024))

      pid=$(/usr/bin/pgrep -x fseventsd) || exit 0
      # the footprint counts compressed and swapped pages, where nearly all of
      # a leak ends up; the resident size does not
      size=$(/usr/bin/footprint -f bytes -p "$pid" | /usr/bin/sed -n 's/.*Footprint: \([0-9][0-9]*\) B.*/\1/p')
      [ "''${size:-0}" -gt "$limit" ] || exit 0

      echo "$(/bin/date '+%F %T') fseventsd ($pid) holds $size bytes, restarting it"
      # on SIGTERM it reads everything back from swap before it exits
      /bin/kill -KILL "$pid"
    '';

    serviceConfig = {
      RunAtLoad = true;
      StartInterval = 900;
      StandardOutPath = "/var/log/fseventsd-guard.log";
      StandardErrorPath = "/var/log/fseventsd-guard.log";
    };
  };
}
