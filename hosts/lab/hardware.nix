{
  config,
  lib,
  modulesPath,
  ...
}:
let
  inherit (lib) enabled;
in
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader = {
    systemd-boot = enabled {
      editor = false;
    };

    efi.canTouchEfiVariables = true;
  };

  # no screen is attached: a start that fails, or a system that hangs, has to restart by itself
  boot.kernelParams = [
    "boot.panic_on_fail"
    "panic=30"
  ];
  systemd.settings.Manager.RuntimeWatchdogSec = "30s";
  # without the usb disk the rest of the system still comes up, and takes a login
  systemd.enableEmergencyMode = false;

  hardware.cpu.amd.updateMicrocode = true;

  boot.initrd.availableKernelModules = [
    "nvme"
    "usbhid"
    "ata_piix"
    "uhci_hcd"
    "virtio_pci"
    "virtio_scsi"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
    "sr_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];
  boot.kernel.sysctl."kernel.perf_event_paranoid" = lib.mkOverride 1 1; # enable profiling for this machine

  fileSystems."/" = {
    device = "/dev/disk/by-label/root";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  fileSystems.${config.boot.loader.efi.efiSysMountPoint} = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [ "noatime" ];
  };

  # swap stays in memory, compressed, and as large as the memory itself. it takes none until
  # something is swapped out
  zramSwap = enabled {
    memoryPercent = 100;
  };
  boot.kernel.sysctl = {
    # compressing a page costs less than reading one back from the disk
    "vm.swappiness" = 180;
    # nothing is gained from reading the neighbours of a page in memory
    "vm.page-cluster" = 0;
  };
}
