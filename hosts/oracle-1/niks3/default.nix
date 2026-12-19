{
  config,
  lib,
  niks3,
  pkgs,
  ...
}:
let
  url = "cache.r3dlust.com";
  s3Url = "s3.cache.r3dlust.com";
  bucket = "nix-cache-1";

  # the projects whose release.yml, on a push to main, publishes their package
  # here and moves the `<project>-<system>` pins to it
  publishers = [
    "caissa"
    "coeus"
    "heimdall"
    "mnemosyne"
    "norn"
    "phoebe"
    "upstreamer"
  ];
in
{
  imports = [ niks3.nixosModules.default ];

  cloudflare.dns = {
    ${url}.a = { };
    ${s3Url}.a = { };
  };

  secrets = {
    cache-token = {
      owner = config.services.niks3.user;
      group = config.services.niks3.group;
      mode = "0400";
    };
    niks3-signing-key = {
      file = ./signing-key.age;
      owner = "niks3";
      group = "niks3";
      mode = "0400";
    };
    niks3-s3-access-key = {
      file = ./s3-access-key.age;
      owner = "niks3";
      group = "niks3";
      mode = "0400";
    };
    niks3-s3-secret-key = {
      file = ./s3-secret-key.age;
      owner = "niks3";
      group = "niks3";
      mode = "0400";
    };
  };

  # the module comes from the niks3 input and the binary from nixpkgs: a
  # module from another release may pass flags the binary doesn't know
  assertions = [
    {
      assertion = pkgs.niks3.version == niks3.packages.${pkgs.stdenv.hostPlatform.system}.niks3.version;
      message = "nixpkgs ships niks3 ${pkgs.niks3.version}: move the niks3 input in flake.nix to v${pkgs.niks3.version}";
    }
  ];

  # niks3's database is a PostgreSQL 17 cluster in /var/lib/postgresql/17;
  # the package must not follow system.stateVersion to a newer major
  services.postgresql.package = pkgs.postgresql_17;

  # niks3 reads its token and keys once, when it starts, from paths that never
  # change: a new one restarts it
  systemd.services.niks3.restartTriggers = map (name: config.secrets.${name}.file) [
    "cache-token"
    "niks3-signing-key"
    "niks3-s3-access-key"
    "niks3-s3-secret-key"
  ];

  # niks3 fetches each OIDC issuer's configuration as it starts and exits if
  # that fails, so it waits for them to answer: a switch restarts it while the
  # network and the resolver restart too
  systemd.services.niks3.serviceConfig.ExecStartPre =
    let
      issuers = lib.mapAttrsToList (_: provider: provider.issuer) config.services.niks3.oidc.providers;
    in
    pkgs.writeShellScript "niks3-wait-for-issuers" ''
      for issuer in ${lib.escapeShellArgs issuers}; do
        until ${lib.getExe pkgs.curl} -sfo /dev/null --max-time 5 "$issuer/.well-known/openid-configuration"; do
          sleep 1
        done
      done
    '';

  services.niks3 = {
    enable = true;
    # nixpkgs' build, which oracle-1 downloads from cache.nixos.org; the
    # module's own default compiles niks3 from source
    package = pkgs.niks3;
    serverPackage = pkgs.niks3;
    httpAddr = "127.0.0.1:25915";
    apiTokenFile = config.secrets.cache-token.path;
    signKeyFiles = [ config.secrets.niks3-signing-key.path ];

    s3 = {
      endpoint = "http://lab:9000";
      inherit bucket;
      publicUrl = "https://${s3Url}";
      bucketLookup = "path";
      region = "us-east-1";
      useSSL = false;
      accessKeyFile = config.secrets.niks3-s3-access-key.path;
      secretKeyFile = config.secrets.niks3-s3-secret-key.path;
    };

    serverUrl = "https://${url}";
    cacheUrl = "https://${url}";
    readProxy.enable = true;

    # Nix asks the cache with the lowest priority first. This one keeps our own
    # projects' builds behind a single USB disk, so every public cache comes
    # before it (cache.nixos.org advertises 40, cachix 41), and it only answers
    # for paths nobody else has.
    priority = 60;

    nginx.enable = false;

    gc = {
      enable = true;
      olderThan = "168h";
      failedUploadsOlderThan = "6h";
      schedule = "daily";
    };

    oidc.providers.github = {
      issuer = "https://token.actions.githubusercontent.com";
      audience = "https://cache.r3dlust.com";

      rules =
        map (project: {
          scopes = [ "write" ];
          pins = [ "${project}-*" ];
          boundClaims = {
            repository = [ "GustavoWidman/${project}" ];
            event_name = [ "push" ];
            ref = [ "refs/heads/main" ];
            workflow_ref = [ "GustavoWidman/${project}/.github/workflows/release.yml@refs/heads/main" ];
          };
        }) publishers
        ++ [
          {
            scopes = [ "write" ];
            pins = [ "zed-*" ];
            boundClaims = {
              repository = [ "GustavoWidman/zed-autobuild" ];
              event_name = [
                "schedule"
                "workflow_dispatch"
              ];
              ref = [ "refs/heads/master" ];
              workflow_ref = [ "GustavoWidman/zed-autobuild/.github/workflows/build.yml@refs/heads/master" ];
            };
          }
          # this repository's deploy pushes niks3 itself, which oracle-1 would
          # otherwise compile whenever nixpkgs or the niks3 input moves
          {
            scopes = [ "write" ];
            pins = [ "niks3-*" ];
            boundClaims = {
              repository = [ "GustavoWidman/nix" ];
              event_name = [
                "push"
                "workflow_dispatch"
              ];
              ref = [ "refs/heads/main" ];
              workflow_ref = [ "GustavoWidman/nix/.github/workflows/deploy.yml@refs/heads/main" ];
            };
          }
          {
            scopes = [ "write" ];
            boundClaims = {
              repository = [ "c0h1b4/oxi" ];
              event_name = [ "push" ];
              ref = [ "refs/heads/*" ];
            };
          }
        ];
    };
  };

  services.upstreamer.virtualHosts = {
    # Preserve the signed Host, path, and query; never strip the bucket prefix.
    ${s3Url}.routes = [
      {
        when.path = [
          "/${bucket}"
          "/${bucket}/*"
        ];
        proxy = {
          to = config.services.niks3.s3.endpoint;
          timeouts = {
            dial = "5s";
            responseHeader = "300s";
            idle = "2m";
          };
        };
      }
      {
        respond = {
          status = 404;
          body = "Not found";
        };
      }
    ];

    # reads are one S3 object each, which answers within seconds, even from a
    # disk spinning up; without the storage they would wait out the timeout,
    # so they get a short one. /api/ is uploads and admin, which may check a
    # whole closure before answering.
    ${url}.routes = [
      {
        name = "reads";
        when = {
          method = [
            "GET"
            "HEAD"
          ];
          none = [ { path = "/api/*"; } ];
        };
        proxy = {
          to = "http://${config.services.niks3.httpAddr}";
          timeouts = {
            dial = "5s";
            responseHeader = "15s";
            idle = "2m";
          };
        };
      }
      {
        proxy = {
          to = "http://${config.services.niks3.httpAddr}";
          timeouts = {
            dial = "5s";
            responseHeader = "60s";
            idle = "2m";
          };
        };
      }
    ];
  };
}
