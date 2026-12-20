{
  config,
  lib,
  options,
  ...
}:
let
  # epitaph's compiled boot decrypts before any activation snippet runs, so
  # its manager makes the host key itself, the way age.hostKey.create does
  compiled =
    options ? boot.epitaph.compiled.agenix.createIdentities && config.boot.epitaph.compiled.enable;
in
{
  # the host key exists before agenix decrypts with it, at boot and on every
  # switch
  system.activationScripts = lib.mkIf (!compiled) {
    ageHostKey.text = lib.getExe config.age.hostKey.create;
    agenixInstall.deps = [ "ageHostKey" ];
  };

  boot = lib.optionalAttrs (options ? boot.epitaph.compiled.agenix.createIdentities) {
    epitaph.compiled.agenix.createIdentities = lib.mkIf compiled [
      { inherit (config.age.hostKey) path; }
    ];
  };
}
