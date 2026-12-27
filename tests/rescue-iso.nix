# the image of rescue/, byte for byte as it goes on a stick, in uefi machines with an nvme disk:
# it takes a login over ssh, goes on without the stick, starts nothing it finds on the disk, and
# restarts when nobody logs in.
{ pkgs, iso }:
pkgs.runCommand "rescue-iso"
  {
    nativeBuildInputs = [
      pkgs.openssh
      pkgs.python3
      pkgs.qemu_kvm
    ];
    requiredSystemFeatures = [ "kvm" ];
    env = {
      ISO = "${iso}/iso/${iso.isoName}";
      FIRMWARE = pkgs.OVMF.firmware;
      VARIABLES = pkgs.OVMF.variables;
    };
  }
  ''
    python3 ${./rescue-iso.py}
    touch $out
  ''
