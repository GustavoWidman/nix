{
  coeus,
  config,
  isDarwin,
  lib,
  ...
}:
let
  id = "97355560-d822-4fcf-9fe7-e359a026ff85";
  name = "coeus.r3dlust.com";
  web = config.services.coeus.web;
in
{
  # every server connects to this tunnel, so its name belongs to the fleet
  # rather than to any one machine
  cloudflare.fleet.dns.${name}.cname = {
    target = "${id}.cfargotunnel.com";
    proxied = true;
  };

  cloudflare.account = "471fb436adccbe82b805cad292e8671d";

  # answers with coeus's own offline page when no server is connected to the
  # tunnel; the dashboard's api and live stream bypass it
  cloudflare.fleet.workers.coeus-offline = {
    module = coeus.lib.offlineWorker { hosts = lib.coeusWebHosts; };
    compatibilityDate = "2026-11-01";
    routes = [ "${name}/*" ];
    bypass = [ "${name}/api/*" ];
  };

  # the dashboard itself, served from every serving machine through the
  # tunnel. its secrets live under modules/server so only those machines (and
  # the admins) open them. on a mac, coeus web runs as its own user, which has
  # to own them; on nixos systemd hands them over as credentials.
  secrets = lib.mkIf web.enable {
    coeus-session-key = {
      file = ../server/tunnel/session-key.age;
      owner = lib.mkIf config.isDarwin "_coeusweb";
    };
    coeus-tunnel = {
      file = ../server/tunnel/credentials.age;
      owner = lib.mkIf config.isDarwin "_coeusweb";
    };
    # the fleet key once more: `coeus-key` belongs to the main user
    coeus-control-key = {
      file = ./coeus/key.age;
      owner = lib.mkIf config.isDarwin "_coeusweb";
    };
  };

  services.coeus.web = lib.mkIf (lib.servesCoeusWeb config.metadata) {
    enable = true;
    publicOrigin = "https://${name}";
    sessionKeyFile = config.secrets.coeus-session-key.path;
    # signing in happens on the tailnet alone, on any serving machine
    signin.urls = map (
      host: "https://${host}.tail4a3ea.ts.net:${toString web.signin.port}"
    ) lib.coeusWebHosts;
    tunnel = {
      inherit id;
      credentialsFile = config.secrets.coeus-tunnel.path;
    };
    # orders from the app, for whoever the tailnet policy grants
    # `r3dlust.com/cap/coeus`. that must not be a server: any program there
    # could then deploy to the whole fleet
    control = {
      enable = true;
      keyFile = config.secrets.coeus-control-key.path;
    };
  };
}
# coeus web reads its settings and keys once, when it starts. on nixos the
# module restarts it for new settings, and this for new keys. launchd restarts
# a daemon only when its own definition changes, so on a mac that names them all
// lib.optionalAttrs (!isDarwin) {
  systemd.services.coeus-web.restartTriggers = lib.mkIf web.enable [
    config.secrets.coeus-session-key.file
    config.secrets.coeus-control-key.file
  ];
}
// lib.optionalAttrs isDarwin {
  launchd.daemons.coeus-web = lib.mkIf web.enable {
    serviceConfig.EnvironmentVariables.COEUS_WEB_READS = lib.concatMapStringsSep " " (file: "${file}") [
      config.environment.etc."coeus/web.toml".source
      config.secrets.coeus-session-key.file
      config.secrets.coeus-control-key.file
    ];
  };
}
