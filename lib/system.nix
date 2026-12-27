_: self: super:
let
  inherit (self)
    collectNix
    concatMap
    filter
    getAttrFromPath
    hasAttrByPath
    remove
    ;

  # a machine that runs another input's service imports that module itself
  fleetInputs = [
    "agenix"
    "bifrost"
    "coeus"
    "determinate"
    "home-manager"
    "kache"
    "nix-homebrew"
    "norn"
    "phoebe"
    "rift"
  ];

  fleetOverlays = [
    "agenix"
    "rift"
  ];

  # directory order is import order, which decides how list options merge
  classes = {
    nixos = {
      build = super.nixosSystem;
      inputModules = "nixosModules";
      directories = {
        desktop = [
          "linux"
          "desktop"
          "dev"
        ];
        dev-server = [
          "linux"
          "dev"
          "server"
        ];
        server = [
          "linux"
          "server"
        ];
      };
    };

    darwin = {
      build = super.darwinSystem;
      inputModules = "darwinModules";
      directories = {
        desktop = [
          "macos"
          "desktop"
          "dev"
        ];
        dev-server = [
          "macos"
          "dev"
        ];
        server = [ "macos" ];
      };
    };
  };
in
{
  mkSystem =
    inputs: name:
    let
      host = import ../hosts/${name}/flake.nix;
      inherit (host) metadata;
      class = classes.${metadata.class};
      inputModules = [
        class.inputModules
        "default"
      ];
    in
    class.build {
      specialArgs = inputs // {
        inherit inputs;
        isDarwin = metadata.class == "darwin";
        keys = import ../keys.nix;
        lib = self;
      };

      modules = [
        host.module
        {
          inherit metadata;
          # a service's phoebe.nix is data for lib/phoebe.nix, not a module
          imports =
            collectNix ../hosts/${name}
            |> remove ../hosts/${name}/flake.nix
            |> filter (path: baseNameOf path != "phoebe.nix");
          networking.hostName = metadata.hostname;
          nixpkgs.hostPlatform = metadata.architecture;
        }
        { nixpkgs.overlays = map (input: inputs.${input}.overlays.default) fleetOverlays; }
      ]
      ++ concatMap (directory: collectNix ../modules/${directory}) (
        [ "common" ] ++ class.directories.${metadata.type}
      )
      ++ (
        fleetInputs
        |> map (input: inputs.${input})
        |> filter (hasAttrByPath inputModules)
        |> map (getAttrFromPath inputModules)
      );
    };
}
