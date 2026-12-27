{ ... }:

{
  services.nfs.server = {
    enable = true;

    # mountpoint: with the disk missing, the empty directory under it is not exported
    exports = ''
      /mnt/encrypted *(rw,sync,mountpoint,no_subtree_check,all_squash,anonuid=0,anongid=0)
    '';

    # createMountPoints = true;
  };

  systemd.tmpfiles.rules = [
    "d /mnt/encrypted 0755 root root - -"
  ];
}
