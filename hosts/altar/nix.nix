{ lib, ... }:

let
  gib = 1024 * 1024 * 1024;
in
{
  # altar's disk runs close to full with files that nix does not own, and most
  # of its store is in use. under the 50 GiB of the shared settings every build
  # and `nix develop` would wait for a collection that finds little to delete.
  # 20 GiB is still above the free space at which phoebe pages.
  determinateNix.customSettings = {
    min-free = lib.mkForce (20 * gib);
    max-free = lib.mkForce (40 * gib);
  };
}
