"""Kills the largest process that an agent started when swap shoots up.

macOS does not kill a process that takes all memory. It swaps, and a machine
that swaps gigabytes a second answers nothing: once WindowServer has not
answered for long enough, a watchdog kills it, and the login session goes with
it, T3 Code and all its agents included.

How much is swapped says little, since altar works on with 18 GiB in swap. What
stalls it is the speed.
"""

import collections
import ctypes
import os
import signal
import time

GIB = 1 << 30

# swap has shot up when it stands this far above its lowest of the last looks,
# which are a second apart. time in which the machine stalls has no looks, so a
# stall cannot hide a rise.
RISE = 8 * GIB
LOOKS = 30
# after a kill, the next one waits until swap has grown by this much again
AGAIN = 2 * GIB
# killing anything smaller would not help
SMALLEST = GIB

T3 = "/Applications/T3 Code (Nightly).app/"
# whose commands these are: macOS keeps the app that is responsible for a
# process, also once the process has left the shell that started it
APPS = (T3 + "Contents/MacOS/T3 Code (Nightly)", "/.opencode/bin/opencode")
# the agents themselves are left alone, or a thread would end with its command
AGENTS = ("claude", "codex", "opencode")

libc = ctypes.CDLL(None)


def swap_used():
    # struct xsw_usage: total, available, used
    usage = (ctypes.c_uint64 * 4)()
    size = ctypes.c_size_t(ctypes.sizeof(usage))
    if libc.sysctlbyname(b"vm.swapusage", usage, ctypes.byref(size), None, 0):
        raise OSError("vm.swapusage cannot be read")
    return usage[2]


def pids():
    room = (ctypes.c_int * (libc.proc_listallpids(None, 0) + 64))()
    return room[: libc.proc_listallpids(room, ctypes.sizeof(room))]


def footprint(pid):
    # ri_phys_footprint of struct rusage_info_v0. it counts compressed and
    # swapped pages, which the resident size leaves out.
    usage = (ctypes.c_uint64 * 12)()
    return 0 if libc.proc_pid_rusage(pid, 0, usage) else usage[9]


def path(pid):
    name = ctypes.create_string_buffer(4096)
    libc.proc_pidpath(pid, name, len(name))
    return name.value.decode(errors="replace")


def from_agent(pid):
    """Whether an agent started the process, and it is not an agent itself."""
    own = path(pid)
    if own.startswith(T3) or os.path.basename(own) in AGENTS:
        return False
    return path(libc.responsibility_get_pid_responsible_for_pid(pid)).endswith(APPS)


def largest():
    """The largest process that an agent started, as its size and pid."""
    sizes = sorted(((footprint(pid), pid) for pid in pids()), reverse=True)
    return next((it for it in sizes if it[0] and from_agent(it[1])), (0, 0))


class Swap:
    def __init__(self):
        self.looks = collections.deque(maxlen=LOOKS)
        self.since_kill = 0

    def shot_up(self, used):
        self.looks.append(used)
        self.since_kill = min(self.since_kill, used)
        return used > max(min(self.looks) + RISE, self.since_kill + AGAIN)

    def killed(self):
        self.since_kill = self.looks[-1]


def main():
    swap = Swap()
    while True:
        used = swap_used()
        # looked up every time, so that none of this is itself in swap when it
        # is needed
        size, pid = largest()
        if swap.shot_up(used):
            seen = f"swap went from {min(swap.looks) / GIB:.1f} to {used / GIB:.1f} GiB"
            if size >= SMALLEST:
                name = path(pid)
                try:
                    # on any other signal it could read itself back from swap
                    os.kill(pid, signal.SIGKILL)
                    did = f"killed {name} ({pid}), which held {size / GIB:.1f} GiB"
                except ProcessLookupError:
                    did = f"{name} ({pid}) was gone already"
            else:
                did = "no agent runs anything large"
            print(time.strftime("%F %T"), f"{seen}, {did}", flush=True)
            swap.killed()
        time.sleep(1)


if __name__ == "__main__":
    main()
