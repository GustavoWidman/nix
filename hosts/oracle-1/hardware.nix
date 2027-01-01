{
  config,
  lib,
  modulesPath,
  surtr,
  ...
}:
let
  inherit (lib) enabled;
in
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    surtr.nixosModules.default
  ];

  boot.loader = {
    # nobody sees the menu of a server. a key that's held down brings it up, and
    # so does `systemctl reboot --boot-loader-menu=30` for one boot
    timeout = 0;

    surtr = enabled;
    systemd-boot = enabled {
      editor = false;
      configurationLimit = 3;
    };

    efi.canTouchEfiVariables = true;
  };

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "virtio_pci"
    "virtio_scsi"
    "usbhid"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/root";
    fsType = "ext4";
  };

  fileSystems.${config.boot.loader.efi.efiSysMountPoint} = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
  };

  swapDevices = [
    {
      device = "/dev/disk/by-label/swap";
    }
  ];
}
