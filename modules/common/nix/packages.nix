{
  config,
  pkgs,
  nib,
  lib,
  ...
}:
let
  inherit (lib.lists)
    optionals
    ;
in
{
  environment.systemPackages =
    with pkgs;
    [
      nh
      nix-index
      nix-output-monitor
    ]
    ++ optionals config.isDev [
      nixfmt
      nib.packages.${stdenv.hostPlatform.system}.default
    ];
}
