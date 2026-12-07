{ config, pkgs, ... }:
{
  services.hardware.openrgb = {
    enable = true;
    motherboard = "intel";
  };

  # the fan hub's channels and the board's argb headers (the cooler hangs off one) start at zero
  # LEDs, and openrgb sends nothing to an empty zone, so each gets a size before it is switched off.
  # the keyboard is left alone.
  systemd.services.lights-off = {
    description = "Turn off the case lighting";
    wantedBy = [ "multi-user.target" ];
    requires = [ "openrgb.service" ];
    after = [ "openrgb.service" ];
    path = [ config.services.hardware.openrgb.package ];
    # openrgb keeps its client settings and logs under $HOME
    environment.HOME = "/run/lights-off";
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "lights-off";
      TimeoutStartSec = 60;
    };
    script = ''
      # --nodetect sends every command through the running server
      rgb() { openrgb --nodetect "$@"; }

      # the server accepts clients before it has detected every device
      until devices=$(rgb --list-devices) &&
        [[ $devices == *"SL Infinity"* && $devices == *"TUF GAMING Z790"* && $devices == *"Corsair Vengeance"* ]]; do
        sleep 1
      done

      for channel in {0..7}; do rgb -d "SL Infinity" -z "$channel" -sz 64; done
      for header in {1..3}; do rgb -d "TUF GAMING Z790" -z "$header" -sz 120; done
      sleep 1

      rgb -d "SL Infinity" -m custom -c 000000
      rgb -d "TUF GAMING Z790" -m off
      rgb -d "Corsair Vengeance" -m direct -c 000000
    '';
  };

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia.open = true;
  hardware.graphics.enable = true;

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.limine = {
    enable = true;
    secureBoot.enable = true;
    maxGenerations = 3;
    extraEntries = ''
      /Windows 11
        protocol: efi
        path: guid(fbfb5c96-139b-4c26-bc0a-ba3dd4de4ab2):/EFI/Microsoft/Boot/bootmgfw.efi

      /memtest86
        protocol: efi
        path: boot():/limine/efi/memtest86/memtest86.efi
    '';
    additionalFiles = {
      "efi/memtest86/memtest86.efi" = "${pkgs.memtest86-efi}/BOOTX64.efi";
    };
    style = {
      wallpapers = [ ];
      interface = {
        resolution = "1920x1080";
        helpHidden = true;
        branding = "r3dlust's workstation";
        brandingColor = "6";
      };
    };
  };
}
