{
  description = "r3dlust's Nix Config Collection";

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      "https://265866.cachix.org"
      "https://install.determinate.systems"
      # Behind every public cache; also the priority it advertises, which a
      # machine otherwise keeps cached for a week after it changes.
      "https://cache.r3dlust.com?priority=60"
    ];

    extra-trusted-public-keys = [
      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "cache.r3dlust.com-1:Wdkf9mes2ued0P7C7CL3Jax1b4KPuJwQpM3h4G/Z+yI="
      "265866.cachix.org-1:KeHQ4qkDufShpWve8YcDhFsmWLEzMDrDoinVpahhBEc="
    ];

    experimental-features = [
      "cgroups"
      "flakes"
      "nix-command"
      "pipe-operators"
    ];

    builders-use-substitutes = true;
    # a cache that keeps failing, as cache.r3dlust.com does while lab is off,
    # is skipped for a minute after its retries instead of costing them again
    # for every path, and a download that stops moving fails within seconds
    fallback = true;
    stalled-download-timeout = 20;
    flake-registry = "";
    http-connections = 50;
    max-substitution-jobs = 50;
    eval-cores = 0;
    show-trace = true;
    trusted-users = [
      "root"
      "@wheel"
      "@admin"
    ];
    use-cgroups = true;
    warn-dirty = false;
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/*";

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    nixos-mailserver = {
      url = "gitlab:simple-nixos-mailserver/nixos-mailserver/main";

      inputs.nixpkgs.follows = "nixpkgs";
    };

    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crane.url = "github:ipetkov/crane";
    rift = {
      # url = "github:acsandmann/rift";
      url = "github:gustavowidman/rift/feat/nix-compat";
    };

    arion = {
      url = "github:hercules-ci/arion";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    oxi.url = "github:c0h1b4/oxi";

    copyparty = {
      url = "github:9001/copyparty";
      # its own flake takes nixpkgs from the registry, which this flake turns off
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # a release tag with taproot's own nixpkgs, which 265866.cachix.org builds
    taproot.url = "github:265866/taproot/taproot-v0.13.0";
    kache.url = "github:kunobi-ninja/kache";

    # nib-autobuild moves `cached` only once nib's builds for macs and x86_64-linux
    # are in cache.r3dlust.com, so no machine compiles nib. they are made with the
    # nixpkgs nib locks, so it does not follow ours
    nib.url = "github:GustavoWidman/nib-autobuild/cached";

    # zed-autobuild moves `cached` only once every system's build is in
    # cache.r3dlust.com, so no machine compiles zed
    zed.url = "github:GustavoWidman/zed-autobuild/cached";
    # a release of any of these moves its `stable` once every system's build is in
    # cache.r3dlust.com, so no machine compiles them. those builds are made with the
    # nixpkgs each one locks, so none of them follows ours
    bifrost = {
      url = "github:GustavoWidman/bifrost/stable";
      # the proxy its keeper runs. nothing else of bifrost is made with it, so its
      # builds stay the cached ones
      inputs.upstreamer.follows = "upstreamer";
    };
    caissa = {
      url = "github:GustavoWidman/caissa/stable";
      # only its vm test takes it, which no machine runs
      inputs.upstreamer.follows = "upstreamer";
    };
    coeus.url = "github:GustavoWidman/coeus/stable";
    heimdall.url = "github:GustavoWidman/heimdall/stable";
    mnemosyne.url = "github:GustavoWidman/mnemosyne/stable";
    norn.url = "github:GustavoWidman/norn/stable";
    phoebe.url = "github:GustavoWidman/phoebe/stable";
    portfolio.url = "github:GustavoWidman/portfolio/stable";
    surtr.url = "github:GustavoWidman/surtr/stable";
    # upstreamer's release moves `stable` once every system's build is in
    # cache.r3dlust.com, so no machine compiles upstreamer
    upstreamer.url = "github:GustavoWidman/upstreamer/stable";
    # its release moves `stable` once the built site is on cache.r3dlust.com, so
    # oracle-1 does not build it
    upstreamer-site.url = "github:GustavoWidman/upstreamer-site/stable";
    rocky-bot.url = "git+ssh://git@github.com/GustavoWidman/rocky-bot";
    # epitaph moves `stable` once a release's builds are out, so no machine
    # compiles epitaph. they are made with the nixpkgs that epitaph locks: with
    # ours in its place they would be other store paths, which nobody has built
    epitaph = {
      url = "github:GustavoWidman/epitaph-os/stable";
      inputs.home-manager.follows = "home-manager";
    };
    # oracle-1 runs nixpkgs' niks3, which cache.nixos.org builds; this input
    # supplies only its module, so it stays on the release nixpkgs ships
    niks3 = {
      url = "github:Mic92/niks3/v1.19.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nix-darwin,
      ...
    }:
    let
      inherit (nixpkgs.lib)
        const
        filterAttrs
        mapAttrs
        ;

      lib = (nixpkgs.lib.extend (const <| const <| nix-darwin.lib)).extend <| import ./lib inputs;

      machineMetadata = lib.fleet;
      systems = machineMetadata |> mapAttrs (name: _: lib.mkSystem inputs name);
      systemsOf = class: systems |> filterAttrs (name: _: machineMetadata.${name}.class == class);
    in
    mapAttrs (_: system: system.config) systems
    // {
      nixosConfigurations = systemsOf "nixos";
      darwinConfigurations = systemsOf "darwin";

      inherit lib machineMetadata;

      coeus.clientConfig = lib.coeusClientConfig;

      # a live system for a usb stick, to repair or rearrange a machine over ssh
      packages.x86_64-linux.rescue-iso =
        (nixpkgs.lib.nixosSystem {
          modules = [
            ./rescue
            { nixpkgs.hostPlatform = "x86_64-linux"; }
          ];
        }).config.system.build.isoImage;

      # vm tests of this repository's modules
      checks =
        nixpkgs.lib.recursiveUpdate
          (nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (system: {
            tailscale-certificate =
              nixpkgs.legacyPackages.${system}.testers.runNixOSTest
                ./tests/tailscale-certificate.nix;
          }))
          {
            x86_64-linux.rescue-iso = import ./tests/rescue-iso.nix {
              pkgs = nixpkgs.legacyPackages.x86_64-linux;
              iso = self.packages.x86_64-linux.rescue-iso;
            };
          };
    };
}
