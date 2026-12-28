{
  config,
  fenix,
  lib,
  pkgs,
  ...
}:

let
  kacheExe = "${config.services.kache.package}/bin/kache";
  # before 2.5.1, `kache stats` can drop the daemon's locks on the index. cache.nixos.org has
  # built the 2.5.1 of this nixpkgs. as an input of the flake it would land in the registry of
  # machines that run no kache, so it is named here, until pkgs.kache has the fix
  nixpkgsWithFix = builtins.getFlake "github:NixOS/nixpkgs/cdaea047fcab9e534ffff5011e32872ec500665d?narHash=sha256-2rvXFYkA23euPm2t5DRYd3QPDFRqZ29gRciOCJCUpuU%3D";
  kachePackage =
    if lib.versionAtLeast pkgs.kache.version "2.5.1" then
      pkgs.kache
    else
      nixpkgsWithFix.legacyPackages.${config.metadata.architecture}.kache;
  rustToolchain = fenix.packages.${config.metadata.architecture}.complete.withComponents [
    "cargo"
    "clippy"
    "rustc"
    "rustfmt"
    "rust-analyzer"
    "rust-src"
  ];
in
{
  services.kache = {
    enable = true;
    package = kachePackage;
    daemon.enable = true;
    rustcWrapper = true;
    settings.cache = {
      local_max_size = "50G";
      clean_incremental = true;
      daemon_idle_timeout_secs = 600;

      # linked programs and test binaries would fill most of the store and are rarely restored:
      # an edit anywhere below them changes their key. the same goes for a library under edit, but
      # kache spots those by itself: it keeps their incremental state in the target directory and
      # stores no version of them. that only works while cargo's incremental builds are left on
      cache_executables = false;

      # a restore takes about this long, so it saves nothing on a quicker compile. each stored
      # result is also flushed to disk file by file, which writes far more than its size
      min_store_compile_ms = 150;

      # the size limit counts bytes, so results of a few hundred bytes would pile up under it
      gc_max_age_hours = 7 * 24;

      # incremental state goes with the build units it belongs to, and a large crate keeps 2 GB
      # of it per variant, in the target directory of every worktree. a unit that is needed
      # again comes back from the store or is compiled
      auto_clean_unused_units_days = 3;
    };
  };

  environment.systemPackages = [
    rustToolchain
    pkgs.cargo-sweep
    pkgs.cargo-info
    pkgs.sqlx-cli
  ];

  environment.variables = {
    RUSTC_WRAPPER = kacheExe;
  }
  // lib.optionalAttrs config.isDarwin {
    DYLD_FALLBACK_LIBRARY_PATH = "${rustToolchain}/lib";
  };

  home-manager.sharedModules = [
    (
      { osConfig, ... }:
      {
        home.sessionVariables = {
          RUSTC_WRAPPER = kacheExe;
        }
        // lib.optionalAttrs osConfig.isDarwin {
          DYLD_FALLBACK_LIBRARY_PATH = "${rustToolchain}/lib";
        };

        home.file.".cargo/config.toml" = {
          text = ''
            [net]
            git-fetch-with-cli = true

            [build]
            rustc-wrapper="${kacheExe}"
          '';
          force = true;
        };
      }
    )
  ];
}
