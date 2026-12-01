# every machine's age recipient and the groups secrets are shared with, and
# every machine's ssh host key, read from hosts/: a machine is a directory
# with a flake.nix, its recipient is the first line of its age.pub, its ssh
# host key the first line of its host.pub, and its groups follow from its
# metadata.
#
# a recipient is the public half of the machine's age host key,
# /etc/age/host_key: a post-quantum ML-KEM-768 + X25519 key, so secrets
# kept in this public repository stay closed to a quantum computer.
#
# `ci` is the deploy workflow's own recipient, in .github/ci.pub: not a
# machine, and in no group, so it opens only the secrets `recipients` names
# it for. `ssh` holds the ssh host keys, by machine, and `ssh.admins`, the
# admins' ones.
#
# builtins only: agenix's CLI evaluates this through secrets.nix with plain
# nix, and coeus through .coeus/bootstrap.nix, neither with nixpkgs.
let
  inherit (builtins)
    attrNames
    filter
    head
    isString
    listToAttrs
    map
    pathExists
    readDir
    readFile
    split
    ;

  entries = readDir ./hosts;
  names = filter (name: entries.${name} == "directory" && pathExists ./hosts/${name}/flake.nix) (
    attrNames entries
  );

  machine =
    name:
    let
      metadata = (import ./hosts/${name}/flake.nix).metadata;
    in
    metadata
    // {
      inherit name;
      admin = metadata.admin or false;
      recipient = firstLine ./hosts/${name}/age.pub;
      hostKey = firstLine ./hosts/${name}/host.pub;
    };

  # sorted by name, as readDir lists them
  machines = map machine names;
  firstLine = file: head (filter (line: isString line && line != "") (split "\n" (readFile file)));
  recipientsOf = keep: map (machine: machine.recipient) (filter keep machines);
  byName =
    field:
    listToAttrs (
      map (machine: {
        inherit (machine) name;
        value = machine.${field};
      }) machines
    );
in
byName "recipient"
// {
  admins = recipientsOf (machine: machine.admin);
  linux = recipientsOf (machine: machine.class == "nixos");
  darwin = recipientsOf (machine: machine.class == "darwin");
  desktop = recipientsOf (machine: machine.type == "desktop");
  server = recipientsOf (machine: machine.type == "dev-server" || machine.type == "server");
  dev = recipientsOf (machine: machine.type == "desktop" || machine.type == "dev-server");
  all = recipientsOf (_: true);
  ci = firstLine ./.github/ci.pub;

  ssh = byName "hostKey" // {
    admins = map (machine: machine.hostKey) (filter (machine: machine.admin) machines);
  };
}
