{ pkgs, ... }:

{
  environment.systemPackages = [
    pkgs.codex
    pkgs.qemu
    pkgs.uv
  ];
}
