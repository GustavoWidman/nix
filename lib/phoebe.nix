_: self: _:
let
  inherit (self)
    attrNames
    concatMap
    filterAttrs
    fleet
    mapAttrs
    pathExists
    readDir
    ;

  # every machine that has a tailnet address; the others wait for one
  machines =
    fleet
    |> filterAttrs (_: machine: machine.address or null != null)
    |> mapAttrs (
      _: machine:
      {
        os = machine.class;
        alwaysOn = machine.type != "desktop";
        inherit (machine) address;
      }
      # what a host sets for itself, like `mute` and `minDiskFree`
      // machine.phoebe or { }
    );

  # hosts/<host>/<service>/phoebe.nix, as the registry's entry of that
  # service: the folder names it and the host is its machine
  declared =
    host:
    readDir ../hosts/${host}
    |> filterAttrs (
      service: type: type == "directory" && pathExists ../hosts/${host}/${service}/phoebe.nix
    )
    |> attrNames
    |> map (
      service:
      import ../hosts/${host}/${service}/phoebe.nix
      // {
        name = service;
        machine = host;
      }
    );
in
{
  # phoebe's registry of the fleet, `services.phoebe.fleet`. it is read from
  # each host's metadata and the phoebe.nix beside each service, never from a
  # machine's configuration, so every machine builds the same one on its own
  phoebeFleet = {
    inherit machines;

    nodes = machines |> filterAttrs (name: _: self.servesCoeusWeb fleet.${name}) |> attrNames;

    # a service is its machine and its name, so two hosts may each hold a
    # folder of one name, and one host can't hold two
    services = attrNames machines |> concatMap declared;
  };
}
