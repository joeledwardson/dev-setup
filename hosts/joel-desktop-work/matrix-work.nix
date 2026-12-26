{ config, pkgs, pkgs-unstable, ... }:

let
  work = import ../../modules/work-network.nix;
  # named records beat the *.joels-stuff.co.uk wildcard, which points at worker207
  domain = "matrix.${work.domain}";
  lanAddress = work.joel-desktop-work;
  # the iMessage bridge registration's url points here, so Synapse can reach the Mac
  macDomain = "mac-mini.${work.domain}";
  macLanAddress = work.joels-mac-mini;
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
      # Double puppeting syncs read receipts as @jollof; see ADR-011.
      app_service_config_files = [
        config.age.secrets.matrix-doublepuppet-work.path
        # iMessage bridge runs on the Mac mini, see hosts/joels-mac-mini/darwin.nix
        config.age.secrets.mautrix-imessage-registration.path
      ];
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

  # Bridges copied from streaming-server/matrix.nix. Telegram has no double puppeting
  # until nixpkgs ships the Go bridge (nixpkgs PR 581772).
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
    environmentFile = config.age.secrets.matrix-doublepuppet-env.path;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
      double_puppet.secrets.${serverName} = "as_token:$DOUBLEPUPPET_AS_TOKEN";
    };
  };

  services.mautrix-signal = {
    enable = true;
    # Signal requires uploadLength for attachments, supported since 26.11.
    package = pkgs-unstable.mautrix-signal;
    environmentFile = config.age.secrets.matrix-doublepuppet-env.path;
    settings = {
      homeserver = {
        address = "http://localhost:8008";
        domain = serverName;
      };
      bridge.permissions = { "@jollof:${serverName}" = "admin"; };
      double_puppet.secrets.${serverName} = "as_token:$DOUBLEPUPPET_AS_TOKEN";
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
    environmentFile = config.age.secrets.matrix-doublepuppet-env.path;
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
      double_puppet.secrets.${serverName} = "as_token:$DOUBLEPUPPET_AS_TOKEN";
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
  age.secrets.matrix-doublepuppet-work = {
    file = ../../secrets/matrix-doublepuppet-work.age;
    owner = "matrix-synapse";
  };
  # Systemd reads this env file as root; bridge users do not need access.
  age.secrets.matrix-doublepuppet-env.file = ../../secrets/matrix-doublepuppet-env.age;

  age.secrets.mautrix-imessage-registration = {
    file = ../../secrets/mautrix-imessage-registration.age;
    owner = "matrix-synapse";
  };

  # Restart Synapse when appservice registrations change.
  systemd.services.matrix-synapse.restartTriggers = [
    ../../secrets/matrix-doublepuppet-work.age
    ../../secrets/mautrix-imessage-registration.age
  ];

  # work cloudflare token, same as worker207's web.nix
  age.secrets.work-cloudflare-env = {
    file = ../../secrets/work-cloudflare-env.age;
    owner = "root";
  };

  services.caddy = {
    enable = true;
    package = pkgs.callPackage ../../pkgs/caddy-cloudflare.nix { };
    environmentFile = config.age.secrets.work-cloudflare-env.path;
    globalConfig = ''
      acme_dns cloudflare {env.CF_API_TOKEN}
      auto_https disable_redirects
    '';
    virtualHosts.${domain}.extraConfig = "reverse_proxy localhost:8008";
  };

  systemd.services.work-matrix-dns = {
    description = "Point ${domain} and ${macDomain} at their work LAN addresses";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ (pkgs.callPackage ../../pkgs/cloudflare-upsert-a.nix { }) ];
    script = ''
      cloudflare-upsert-a ${work.domain} ${domain} ${lanAddress}
      cloudflare-upsert-a ${work.domain} ${macDomain} ${macLanAddress}
    '';
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = config.age.secrets.work-cloudflare-env.path;
    };
  };
}
