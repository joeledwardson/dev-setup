{ config, pkgs, ... }:

let
  domain = "joel-desktop-work.joels-netflix.com";
  lanAddress = "10.144.0.15";
  serverName = "work.jollof.chat";
in {
  # The bridges still depend on libolm.
  nixpkgs.config.permittedInsecurePackages = [ "olm-3.2.16" ];

  services.matrix-synapse = {
    enable = true;
    settings = {
      server_name = serverName;
      public_baseurl = "https://${domain}/";
      registration_shared_secret_path =
        config.age.secrets.matrix-registration.path;
      database.name = "sqlite3";
      listeners = [{
        port = 8008;
        bind_addresses = [ "127.0.0.1" ];
        type = "http";
        tls = false;
        x_forwarded = true;
        resources = [{ names = [ "client" ]; compress = false; }];
      }];
    };
  };

  # Bridges copied from streaming-server/matrix.nix, without double puppeting.
  services.mautrix-telegram = {
    enable = true;
    environmentFile = config.age.secrets.mautrix-telegram-env.path;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      telegram = {
        api_id = 0;
        api_hash = "";
      }; # real values via environmentFile
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
    };
  };

  services.mautrix-whatsapp = {
    enable = true;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
    };
  };

  services.mautrix-signal = {
    enable = true;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
    };
  };

  # TODO: Remove this override when nixpkgs includes the Facebook fix in 26.08.1.
  services.mautrix-meta.package = pkgs.mautrix-meta.overrideAttrs (old: {
    version = "26.08.1";
    src = pkgs.fetchFromGitHub {
      owner = "mautrix";
      repo = "meta";
      tag = "v0.2608.1";
      hash = "sha256-xTfbLtQ1lo6ukWlGjNwjxYaLMod6hljhQEcwdSgoBcQ=";
    };
    vendorHash = "sha256-CCGF13D0QO2GAE+kN/7xl924rSloqikDoGPr00clofI=";
    # Override the embedded version tag along with the source.
    ldflags = [ "-s" "-w" "-X" "main.Tag=v0.2608.1" ];
  });

  services.mautrix-meta.instances.facebook = {
    enable = true;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
      # Allow plain commands to the Facebook bridge.
      encryption = {
        allow = false;
        default = false;
        require = false;
      };
      # Catch up on messages received during downtime.
      backfill = {
        enabled = true;
        max_initial_messages = 50;
        max_catchup_messages = 500;
        unread_hours_threshold = 720;
        threads.max_initial_messages = 50;
      };
    };
  };

  age.secrets.matrix-registration = {
    file = ../../secrets/matrix-registration.age;
    owner = "matrix-synapse";
  };
  age.secrets.mautrix-telegram-env = {
    file = ../../secrets/mautrix-telegram-env.age;
    owner = "mautrix-telegram";
  };

  age.secrets.caddy-cloudflare-env = {
    file = ../../secrets/caddy-cloudflare-env.age;
    owner = "root";
  };

  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
      hash = "sha256-tubXIDCJnO2mvdnPlZclwDhNGaeeYLSt7lnni3+pXDo=";
    };
    environmentFile = config.age.secrets.caddy-cloudflare-env.path;
    globalConfig = ''
      acme_dns cloudflare {env.CF_API_TOKEN}
      auto_https disable_redirects
    '';
    virtualHosts.${domain}.extraConfig = "reverse_proxy localhost:8008";
  };

  systemd.services.work-matrix-dns = {
    description = "Point ${domain} at the work desktop LAN address";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.httpie pkgs.jq ];
    script = ''
      api="https://api.cloudflare.com/client/v4"
      auth="Authorization:Bearer $CF_API_TOKEN"
      zoneId=$(http --check-status --ignore-stdin GET "$api/zones" name==joels-netflix.com "$auth" | jq -r '.result[0].id')
      recordId=$(http --check-status --ignore-stdin GET "$api/zones/$zoneId/dns_records" type==A name==${domain} "$auth" | jq -r '.result[0].id // empty')
      if [ -z "$recordId" ]; then
        http --check-status --ignore-stdin POST "$api/zones/$zoneId/dns_records" "$auth" \
          type=A name=${domain} content=${lanAddress} ttl:=300 proxied:=false
      else
        http --check-status --ignore-stdin PUT "$api/zones/$zoneId/dns_records/$recordId" "$auth" \
          type=A name=${domain} content=${lanAddress} ttl:=300 proxied:=false
      fi
    '';
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = config.age.secrets.caddy-cloudflare-env.path;
    };
  };
}
