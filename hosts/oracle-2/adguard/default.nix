{
  pkgs,
  config,
  lib,
  ...
}:
let
  inherit (lib)
    enabled
    ;
in
{
  cloudflare.dns."dns.r3dlust.com".a = { };

  networking.certificates."dns.r3dlust.com" = {
    enable = true;
    group = "dns-certs";
    users = [ "adguardhome" ];
  };

  # the proxy's defaults name the client to adguard: Host, X-Forwarded-*, and
  # X-Real-IP, with any CF-Connecting-IP or True-Client-IP a client sent replaced
  # by its real address.
  services.upstreamer.virtualHosts."dns.r3dlust.com".proxy = {
    to = "https://127.0.0.1:3443";
    tlsSkipVerify = true;
  };

  # port 853 is open to the internet, and adguard logs an error for every scanner
  # that speaks no tls it knows or hangs up halfway
  services.phoebe.logs.ignore."adguardhome.service" = [
    "dnsproxy: (reading msg|closing conn) proto=tcp err="
  ];

  services.adguardhome = enabled {
    settings = {
      http = {
        address = "127.0.0.1:3000";
      };

      dns = {
        # i'd like to be able to specify what host i want to bind each port in
        # i don't like binding 3443 to 0.0.0.0, i'd like to have
        # 127.0.0.0.1:3443 -> 0.0.0.0:443 (via upstreamer)
        # 0.0.0.0:853 (DNS over TLS, exposed)
        # but... it's whatever, the firewall holds it, i guess.

        bind_hosts = [ "0.0.0.0" ];
        port = 0;

        upstream_dns = [
          "h3://cloudflare-dns.com/dns-query"
          "h3://dns.google/dns-query"
        ];
        upstream_mode = "load_balance";
        bootstrap_dns = [
          "1.1.1.1"
          "1.0.0.1"
          "8.8.8.8"
          "8.8.4.4"
        ];

        serve_http3 = true;
        use_http3_upstreams = true;
        enable_dnssec = true;

        serve_plain_dns = true;
        hostsfile_enabled = false;
        use_private_ptr_resolvers = false;
      };

      tls = {
        enabled = true;
        server_name = "dns.r3dlust.com";
        certificate_path = config.networking.certificates."dns.r3dlust.com".paths.fullchain;
        private_key_path = config.networking.certificates."dns.r3dlust.com".paths.key;

        port_https = 3443;
        port_dns_over_tls = 853;
        port_dns_over_quic = 853;
        port_dnscrypt = 0;

        allow_unencrypted_doh = true;
        force_https = false;
      };
    };
    mutableSettings = false;
  };
  secrets.adguardhome-config = {
    file = ./config.yaml.age;
    owner = "adguardhome";
    group = "adguardhome";
    mode = "0600";
  };

  systemd.services.adguardhome =
    let
      baseConfig = (
        (pkgs.formats.yaml { }).generate "AdGuardHome.yaml" config.services.adguardhome.settings
      );
    in
    {
      #! Reference:
      # https://github.com/NixOS/nixpkgs/blob/master/nixos/modules/services/networking/adguardhome.nix

      preStart = lib.mkForce ''
        ${lib.getExe pkgs.yaml-merge} "${config.secrets.adguardhome-config.path}" "${baseConfig}" > "$STATE_DIRECTORY/AdGuardHome.yaml"

        chmod 600 "$STATE_DIRECTORY/AdGuardHome.yaml"
      '';

      serviceConfig = {
        User = "adguardhome";
        Group = "adguardhome";
        DynamicUser = lib.mkForce false;
      };
    };

  users.users.adguardhome = {
    name = "adguardhome";
    group = "adguardhome";
    home = "/var/lib/AdGuardHome";
    isSystemUser = true;
    createHome = true;
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/AdGuardHome 0700 adguardhome adguardhome - -"
  ];
  users.groups.adguardhome = {
    name = "adguardhome";
  };

  networking.firewall = {
    allowedTCPPorts = [ 853 ];
    allowedUDPPorts = [ 853 ];
  };
}
