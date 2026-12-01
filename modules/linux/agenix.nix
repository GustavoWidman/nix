{
  config,
  lib,
  ...
}:
{
  # the host key exists before agenix decrypts with it, at boot and on every
  # switch
  system.activationScripts = {
    ageHostKey.text = lib.getExe config.age.hostKey.create;
    agenixInstall.deps = [ "ageHostKey" ];
  };
}
