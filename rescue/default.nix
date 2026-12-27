# a live system to repair or rearrange a machine from, started from a usb stick and worked on over
# ssh, on machines that may have no screen. it runs from memory, so the stick can come out once it
# is up, and it leaves the machine's own disks alone until someone logs in and says otherwise.
{
  config,
  lib,
  modulesPath,
  pkgs,
  ...
}:
let
  inherit (lib) mkForce;
in
{
  imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];

  networking.hostName = "rescue";
  image.baseName = mkForce "rescue";
  isoImage = {
    volumeID = "RESCUE";
    squashfsCompression = "zstd -Xcompression-level 6";
  };

  boot = {
    loader.timeout = mkForce 3;
    kernelParams = [
      "copytoram"
      # root on a tmpfs has no disk to look for partitions on, and none should be looked for
      "systemd.gpt_auto=0"
      # nobody sees a machine without a screen stop, so it restarts
      "boot.panic_on_fail"
      "panic=30"
    ];
    kernelModules = [ "nbd" ];
    supportedFilesystems.zfs = mkForce false;

    swraid.enable = mkForce false;
    # volume groups start when asked to, neither here nor in the initrd
    initrd.services.lvm.enable = false;
  };
  environment.etc."lvm/lvm.conf".text = "global/event_activation = 0";
  # the tools and drivers of thin pools
  services.lvm.boot.thin.enable = true;

  systemd.settings.Manager.RuntimeWatchdogSec = "60s";

  # a machine nobody reaches goes back to its own system: the next start is no longer the stick's
  # if the stick was picked for one start only
  systemd.services.give-up = {
    description = "Restart unless somebody logged in";
    serviceConfig.Type = "oneshot";
    script = ''
      # the id of logind's message about a new session
      logins=$(journalctl --boot --quiet --output=cat MESSAGE_ID=8d45620c1a4348dbb17410da57c60c66)
      if [ -z "$logins" ]; then
        systemctl reboot
      fi
    '';
  };
  systemd.timers.give-up = {
    wantedBy = [ "timers.target" ];
    timerConfig.OnBootSec = "20min";
  };

  # reachable as rescue.local, and without a dhcp server at the link-local address its network
  # card's hardware address gives
  services.avahi = {
    enable = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };
  networking.networkmanager.connectionConfig."ipv6.addr-gen-mode" = 0; # eui64

  services.openssh.settings = {
    PermitRootLogin = "prohibit-password";
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
  };
  # the keys github.com/GustavoWidman.keys lists
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP8n2FRKUacVhba0WZzhbEEmxFelI7cXFF8lAdB2W+1b"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFmqzekPjlcxPP9alZlBnk9mr0brny6vxQ0S1+KYtEFo"
  ];

  # a session that logs itself in would pass for a person
  services.getty = {
    autologinUser = mkForce null;
    helpLine = mkForce ''

      rescue: ssh root@rescue.local, or root@\4
      here, log in as root without a password.
      without a login within 20 minutes of the start, the machine restarts.
    '';
  };

  nix.settings.experimental-features = [
    "flakes"
    "nix-command"
    "pipe-operators"
  ];

  documentation.nixos.enable = mkForce false;
  environment.systemPackages = [
    pkgs.age
    pkgs.btrfs-progs
    pkgs.dmidecode
    pkgs.dosfstools
    pkgs.ethtool
    pkgs.f3
    pkgs.fio
    pkgs.htop
    pkgs.iotop-c
    pkgs.iperf3
    pkgs.kexec-tools
    pkgs.lm_sensors
    pkgs.lsof
    pkgs.mbuffer
    pkgs.multipath-tools # kpartx
    pkgs.partclone
    pkgs.pv
    pkgs.python3
    pkgs.qemu-utils
    pkgs.ripgrep
    pkgs.sbctl
    pkgs.tmux
    pkgs.xfsprogs
    pkgs.zstd
  ];
}
