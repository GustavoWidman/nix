{ pkgs, ... }:

{
  # the cpu's Cezanne graphics need the green_sardine firmware
  hardware.firmware = [ pkgs.linux-firmware ];
  hardware.graphics.enable = true;

  users.users.r3dlust.extraGroups = [
    "video"
    "render"
  ];
}
