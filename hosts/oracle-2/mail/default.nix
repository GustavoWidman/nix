{
  config,
  lib,
  pkgs,
  nixos-mailserver,
  oxi,
  ...
}:
let
  inherit (lib)
    mkForce
    enabled
    ;
in
{
  imports = [
    nixos-mailserver.nixosModules.default
    oxi.nixosModules.default
  ];

  cloudflare.dns = {
    "mail.r3dlust.com".a = { };
    "r3dlust.com" = {
      mx = [
        {
          exchange = "mail.r3dlust.com";
          priority = 10;
        }
      ];
      txt = [
        # brevo sends with its own bounce address, so no mail of ours is checked
        # against this: whatever claims a r3dlust.com envelope sender is forged
        "v=spf1 -all"
        "brevo-code:5ba0154555d819372c9dfa33dfae7ba6"
      ];
    };
    "_dmarc.r3dlust.com".txt = [ "v=DMARC1; p=quarantine; rua=mailto:rua@dmarc.brevo.com" ];
    # brevo, the relayhost below, rewrites the mail it relays and signs it
    # again with these two keys, which it hosts and rotates. receivers verify
    # brevo's signature; the rewrite breaks rspamd's.
    "brevo1._domainkey.r3dlust.com".cname.target = "b1.r3dlust-com.dkim.brevo.com";
    "brevo2._domainkey.r3dlust.com".cname.target = "b2.r3dlust-com.dkim.brevo.com";
    # the public half of /var/dkim/r3dlust.com.mail.key, the key rspamd signs
    # with (selector `mail`, rsa 2048, made on first start); a new key there
    # needs its /var/dkim/r3dlust.com.mail.txt copied here.
    "mail._domainkey.r3dlust.com".txt = [
      "v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA0RoIHEKmwqj+dmrznZDKqPnMwgnv4s2hrQay0aj/ZudEpPCYYEtAjoe1ILKys/hYZvTHI1YI2lXVo2jHZQhZZM/UDi1ypX6erGTje92XJZyh/eDw2QAms0zekV/qdGEXw9t4uXzHEDLtd+Q2hqsVj2R/ghLnYG7kG9CajK8rL83c/K4wHUKelv+QzzrNQiIqenqWUU1iMrM/LOUE5qt5RnOCl1QO8mRE2ukZ0mhkXAIW9YXKpHlbHlr3zhYA3cJy+50bUeRdzTEWiJtbGRe4Xzin6wL6LRcNazdBM18BQoSEZEgHPFxAt0gG/BtE7VxG4p5y9XMW/MUpdY8ToqKExQIDAQAB"
    ];
  };

  # Dovecot and Postfix read it too.
  networking.certificates."mail.r3dlust.com" = {
    enable = true;
    group = "mail-certs";
  };

  secrets = {
    mail-sasl-passwd.file = ./sasl_passwd.age;

    mail-dovecot.file = ./dovecot.age;
    mail-postfix.file = ./postfix.age;
  };

  mailserver = enabled {
    stateVersion = 5;
    fqdn = "mail.r3dlust.com";
    domains = [ "r3dlust.com" ];

    accounts = { };

    listeners = {
      imap = enabled; # port 143
      imaps = enabled; # port 993
      pop3 = enabled; # port 110
      pop3s = enabled; # port 995
      submission = enabled; # port 587
      submissions = enabled; # port 465
    };

    x509 = {
      certificateFile = config.networking.certificates."mail.r3dlust.com".paths.cert;
      privateKeyFile = config.networking.certificates."mail.r3dlust.com".paths.key;
    };

    openFirewall = true;

    rejectRecipients = [ ];
    rejectSender = [ ];
  };

  systemd.services.dovecot = {
    preStart = mkForce ''
      mkdir -p /run/dovecot2
      chmod 755 /run/dovecot2
      cp ${config.secrets.mail-dovecot.path} /run/dovecot2/passwd
      ${pkgs.gawk}/bin/awk -F: '{print $1 ":::::::;"}' /run/dovecot2/passwd > /run/dovecot2/userdb
      chmod 600 /run/dovecot2/passwd /run/dovecot2/userdb
      chown dovecot2:dovecot2 /run/dovecot2/passwd /run/dovecot2/userdb
    '';

    restartTriggers = [
      config.secrets.mail-dovecot.path
    ];
  };

  services.postfix = {
    mapFiles.sasl_passwd = mkForce config.secrets.mail-sasl-passwd.path;
    mapFiles.valias = mkForce config.secrets.mail-postfix.path;
    mapFiles.vaccounts = mkForce config.secrets.mail-postfix.path;
    mapFiles.virtual = mkForce config.secrets.mail-postfix.path;

    settings.main = {
      smtp_sasl_auth_enable = true;
      smtp_sasl_password_maps = "hash:/etc/postfix/sasl_passwd";
      smtp_sasl_security_options = "noanonymous";
      smtp_sasl_tls_security_options = "noanonymous";
      smtp_sasl_mechanism_filter = "AUTH LOGIN";
      smtp_tls_security_level = mkForce "encrypt";
      relayhost = [ "[smtp-relay.brevo.com]:587" ];
      header_size_limit = mkForce 1048576;
      message_size_limit = mkForce 19922944;
    };
  };

  systemd.services.postfix = {
    restartTriggers = [
      config.secrets.mail-postfix.path
      config.secrets.mail-sasl-passwd.path
    ];

    preStart = ''
      ${pkgs.postfix}/bin/postmap /var/lib/postfix/conf/valias
      ${pkgs.postfix}/bin/postmap /var/lib/postfix/conf/vaccounts
      ${pkgs.postfix}/bin/postmap /var/lib/postfix/conf/virtual
      ${pkgs.postfix}/bin/postmap /var/lib/postfix/conf/sasl_passwd
    '';
  };

  # rspamd asks spamhaus, surbl, uribl and dnswl about every mail. they refuse
  # the public resolvers behind this machine's own, so it asks them itself
  # through a recursive resolver that nothing else uses
  services.unbound = enabled {
    resolveLocalQueries = false;
    settings.server = {
      interface = [ "127.0.0.1" ];
      port = 5335;
    };
  };
  services.rspamd.locals."options.inc".text = ''
    dns {
      nameserver = ["127.0.0.1:5335"];
    }
  '';
  systemd.services.rspamd = {
    wants = [ "unbound.service" ];
    after = [ "unbound.service" ];
  };

  # Oxi uses the existing mail accounts; no shared application password or
  # additional agenix secret is needed. Keep the old Roundcube volumes intact.
  services.oxi = enabled {
    host = "127.0.0.1";
    port = 37993;
    imapHost = "mail.r3dlust.com";
    imapPort = 993;
    smtpHost = "mail.r3dlust.com";
    smtpPort = 587; # Oxi uses required STARTTLS on this port.
    tlsEnabled = true;
    sessionTimeoutHours = 12;
  };

  systemd.services.oxi = {
    after = [
      "dovecot.service"
      "postfix.service"
    ];
    environment.TRUSTED_PROXIES = "127.0.0.1";
    serviceConfig = {
      StateDirectory = "oxi";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
  };

  services.upstreamer.virtualHosts."mail.r3dlust.com" = {
    headers = {
      X-Content-Type-Options = "nosniff";
      X-Frame-Options = "SAMEORIGIN";
      Referrer-Policy = "same-origin";
    };
    proxy = "http://127.0.0.1:${toString config.services.oxi.port}";
  };
}
