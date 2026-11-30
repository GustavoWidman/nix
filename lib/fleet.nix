_: self: _:
let
  inherit (self)
    const
    elem
    filterAttrs
    mapAttrs
    ;
in
{
  # whether a machine takes the other machines' builds: the nixos servers and
  # dev-servers, the machines modules/server/ configures. the macs and the
  # desktops build only for themselves
  isBuilder =
    metadata:
    metadata.class == "nixos"
    && elem metadata.type [
      "server"
      "dev-server"
    ];

  # every machine's `metadata`, keyed by its directory under `hosts/`
  fleet =
    builtins.readDir ../hosts
    |> filterAttrs (_: type: type == "directory")
    |> mapAttrs (name: const (import ../hosts/${name}/flake.nix).metadata);
}
