{
  ...
}:

let
  encrypted = "/dev/disk/by-label/encrypted";
in
{
  boot.initrd = {
    luks = {
      mitigateDMAAttacks = true;

      devices = {
        cryptdata = {
          device = encrypted;

          keyFile = "/dev/disk/by-id/usb-Generic_Flash-Disk_0111214634-0:0";
          keyFileSize = 4096;
        };
      };
    };
  };

  fileSystems."/mnt/encrypted" = {
    device = "/dev/disk/by-id/dm-name-cryptdata";
    fsType = "xfs";
    options = [
      "noatime"
      "nodiratime"
      "logbufs=8"
      "logbsize=256k"
      "largeio"
      "inode64"
    ];
  };

  # the disk answers about a hundred requests a second, and rustfs takes it for faulty once
  # rust builds keep it waiting. bfq is the only scheduler that shares a disk by IOWeight
  systemd.services.encrypted-disk-scheduler = {
    description = "Share the encrypted disk by weight";
    wantedBy = [ "multi-user.target" ];
    after = [ "mnt-encrypted.mount" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      disk=$(basename "$(readlink -f ${encrypted})")
      echo bfq > "/sys/block/$disk/queue/scheduler"
    '';
  };

  # builds, kache and tests run in user sessions, services in system.slice at the default 100
  systemd.slices.user.sliceConfig.IOWeight = 10;
}
