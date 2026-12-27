import base64
import hashlib
import json
import os
import shutil
import socket
import subprocess
import sys
import threading
import time

ISO = os.environ["ISO"]
MAC = "52:54:00:12:34:56"
LINK_LOCAL = "fe80::5054:ff:fe12:3456"

subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", "key"], check=True)
KEY = open("key.pub").read()


class Machine:
    """A machine that starts the image from a usb stick, beside an nvme disk of its own."""

    def __init__(self, name, disk, port, credentials=None):
        self.name, self.port = name, port
        variables = f"{name}.vars"
        shutil.copyfile(os.environ["VARIABLES"], variables)
        os.chmod(variables, 0o600)
        # systemd takes credentials from the firmware's tables, which gives the test a key of its
        # own without a change to the image
        credentials = {"ssh.authorized_keys.root": KEY, **(credentials or {})}
        self.started = time.monotonic()
        self.qemu = subprocess.Popen(
            [
                "qemu-system-x86_64", "-machine", "q35,accel=kvm", "-cpu", "host", "-smp", "2",
                "-m", "5120", "-display", "none", "-no-reboot",
                "-drive", f"if=pflash,format=raw,readonly=on,file={os.environ['FIRMWARE']}",
                "-drive", f"if=pflash,format=raw,file={variables}",
                "-drive", f"if=none,id=disk,format=raw,file={disk}",
                "-device", "nvme,drive=disk,serial=disk",
                "-device", "qemu-xhci",
                "-drive", f"if=none,id=stick,format=raw,readonly=on,file={ISO}",
                "-device", "usb-storage,id=usb-stick,drive=stick,removable=on",
                "-netdev", f"user,id=net,hostfwd=tcp:127.0.0.1:{port}-:22",
                "-device", f"virtio-net-pci,netdev=net,mac={MAC}",
                "-qmp", f"unix:{name}.qmp,server=on,wait=off",
                *(
                    argument
                    for key, value in credentials.items()
                    for argument in (
                        "-smbios",
                        "type=11,value=io.systemd.credential.binary:"
                        f"{key}={base64.b64encode(value.encode()).decode()}",
                    )
                ),
            ]
        )  # fmt: skip

    def log(self, message):
        print(f"{self.name} {time.monotonic() - self.started:5.0f}s: {message}", flush=True)

    def ssh(self, command, *options, timeout=60):
        return subprocess.run(
            [
                "ssh", "-F", "none", "-i", "key", "-p", str(self.port), "-o", "BatchMode=yes",
                "-o", "ConnectTimeout=5", "-o", "StrictHostKeyChecking=no",
                "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR",
                *options, "root@127.0.0.1", command,
            ],
            capture_output=True, text=True, timeout=timeout,
        )  # fmt: skip

    def run(self, command, timeout=60):
        result = self.ssh(command, timeout=timeout)
        if result.returncode != 0:
            raise AssertionError(f"{command!r}: {result.stdout}{result.stderr}")
        return result.stdout.strip()

    def wait_for_login(self):
        while time.monotonic() - self.started < 240:
            if self.qemu.poll() is not None:
                raise AssertionError(f"{self.name}: the machine stopped before a login")
            try:
                if self.ssh("true", timeout=10).returncode == 0:
                    return self.log("takes a login")
            except subprocess.TimeoutExpired:
                pass
            time.sleep(1)
        raise AssertionError(f"{self.name}: no login within 4 minutes")

    def pull_the_stick(self):
        with socket.socket(socket.AF_UNIX) as qmp:
            qmp.connect(f"{self.name}.qmp")
            answers = qmp.makefile()
            answers.readline()
            for command in (
                {"execute": "qmp_capabilities"},
                {"execute": "device_del", "arguments": {"id": "usb-stick"}},
            ):
                qmp.sendall(json.dumps(command).encode() + b"\n")
                while "return" not in (answer := json.loads(answers.readline())):
                    assert "error" not in answer, answer
        self.run("timeout 20 sh -c 'while [ -e /dev/disk/by-label/RESCUE ]; do sleep 0.5; done'")

    def power_off(self):
        self.ssh("systemctl poweroff")
        self.qemu.wait(60)


def equal(what, got, wanted):
    assert got == wanted, f"{what}: {got!r} instead of {wanted!r}"


def digest(path):
    with open(path, "rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def blank(path):
    with open(path, "wb") as file:
        file.truncate(1 << 30)


def someone_logs_in():
    blank("used.img")
    machine = Machine("first", "used.img", 2201)
    machine.wait_for_login()
    equal("the image's file system", machine.run("findmnt -n -o FSTYPE /iso"), "tmpfs")
    equal("the give-up timer", machine.run("systemctl is-active give-up.timer"), "active")
    assert LINK_LOCAL in machine.run("ip -6 addr show scope link"), "no eui64 link-local address"
    equal("the name", machine.run("avahi-resolve -4 -n rescue.local | cut -f1"), "rescue.local")
    refused = machine.ssh("true", "-o", "IdentitiesOnly=yes", "-i", "/dev/null", "-o", "PubkeyAuthentication=no")
    assert refused.returncode != 0, "a login without a key"

    machine.pull_the_stick()
    machine.run("echo 3 > /proc/sys/vm/drop_caches")
    for tool in ("qemu-nbd", "partclone.extfs", "sgdisk", "thin_check", "efibootmgr", "e2image", "f3probe"):
        machine.run(f"command -v {tool}")
    machine.log("goes on without the stick")
    machine.run(
        """
        set -e
        sgdisk -n1:0:+100M -t1:ef00 -n2:0:+100M -t2:8200 -n3:0:0 -t3:8e00 /dev/nvme0n1
        udevadm settle
        mkfs.vfat -n boot /dev/nvme0n1p1
        mkswap -L swap /dev/nvme0n1p2
        vgcreate old /dev/nvme0n1p3
        lvcreate -y -L 100M -n root old
        lvcreate -y -L 200M --thinpool data old
        mkfs.ext4 -q -L root /dev/old/root
        systemctl start give-up.service
        """
    )
    machine.power_off()

    before = digest("used.img")
    machine = Machine("second", "used.img", 2201)
    machine.wait_for_login()
    equal("swap in use", machine.run("swapon --noheadings"), "")
    equal("volumes running", machine.run("dmsetup ls"), "No devices found")
    equal("disks mounted", machine.run("grep nvme /proc/mounts || true"), "")
    machine.run("vgs old")
    machine.power_off()
    equal("the disk", digest("used.img"), before)
    machine.log("left the disk alone")


def nobody_logs_in():
    blank("unused.img")
    soon = "[Timer]\nOnBootSec=\nOnBootSec=90s\n"
    machine = Machine("alone", "unused.img", 2202, {"systemd.unit-dropin.give-up.timer": soon})
    # -no-reboot makes a restart end the machine
    machine.qemu.wait(300)
    machine.log("restarted")
    assert time.monotonic() - machine.started > 90, "restarted before its time"


failures = []


def attempt(test):
    try:
        test()
    except BaseException as error:
        failures.append(f"{test.__name__}: {type(error).__name__}: {error}")


threads = [threading.Thread(target=attempt, args=(test,), daemon=True) for test in (someone_logs_in, nobody_logs_in)]
for thread in threads:
    thread.start()
for thread in threads:
    thread.join()
if failures:
    sys.exit("\n".join(failures))
