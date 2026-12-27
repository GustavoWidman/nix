# altar runs many small rust builds on a soldered-in ssd, so kache keeps only what is worth
# restoring
{ lib, pkgs, ... }:
let
  # before 2.5.1, `kache stats` can drop the daemon's locks on the index. cache.nixos.org has
  # built the 2.5.1 of this nixpkgs. as an input of the flake it would land in every machine's
  # registry, so altar names it here
  nixpkgsWithFix = builtins.getFlake "github:NixOS/nixpkgs/cdaea047fcab9e534ffff5011e32872ec500665d?narHash=sha256-2rvXFYkA23euPm2t5DRYd3QPDFRqZ29gRciOCJCUpuU%3D";
in
{
  services.kache = {
    # gives way to pkgs.kache once that has the fix
    package = lib.mkIf (lib.versionOlder pkgs.kache.version "2.5.1") (
      lib.mkForce nixpkgsWithFix.legacyPackages.${pkgs.stdenv.hostPlatform.system}.kache
    );

    settings.cache = {
      # linked programs and test binaries fill most of the store and are rarely restored: an
      # edit anywhere below them changes their key
      cache_executables = false;

      # a restore takes about this long, so it saves nothing on a quicker compile. each stored
      # result is also flushed to disk file by file, which writes far more than its size
      min_store_compile_ms = 150;

      # the size limit counts bytes, so results of a few hundred bytes would pile up under it
      gc_max_age_hours = 7 * 24;
    };
  };
}
