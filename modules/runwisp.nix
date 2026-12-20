# RunWisp dashboard and scheduler for the agent alert jobs.
# Each host picks its own task list so jobs never run twice.
{ hostName, port, user, configFile, allowedClients }:
{ config, pkgs, ... }:

let
  runwisp = pkgs.callPackage ../pkgs/runwisp.nix { };
  browserPython = pkgs.python3.withPackages (packages: [ packages.playwright ]);
in {
  environment.systemPackages = [ runwisp ];

  # The alert notifier uses the same Telegram bot and channel as Gatus.
  age.secrets.gatus-env = {
    file = ../secrets/gatus-env.age;
    owner = user;
  };

  systemd.services.runwisp = {
    description = "RunWisp scheduled jobs";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    # The jobs execute OpenCode and jq/curl from the system profile.
    path = [
      "/run/current-system/sw"
      pkgs.bash
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];

    environment = {
      HOME = config.users.users.${user}.home;
      RUNWISP_CONFIG = configFile;
      RUNWISP_DATA = "/var/lib/runwisp";
      RUNWISP_HOST = "127.0.0.1";
      RUNWISP_PORT = toString port;
      # Caddy limits this vhost to allowedClients.
      RUNWISP_AUTH = "off";
      # Trust Caddy's X-Forwarded-* headers so RunWisp sees the real client address.
      RUNWISP_TRUSTED_PROXIES = "127.0.0.1/32";
      AGENT_ALERTS_STATE_DIR = "/var/lib/runwisp/agent-alerts";
    } // pkgs.lib.optionalAttrs (config.systemd.user.services ? agent-browser) {
      AGENT_ALERTS_BROWSER_PYTHON = "${browserPython}/bin/python3";
    };

    serviceConfig = {
      User = user;
      EnvironmentFile = config.age.secrets.gatus-env.path;
      StateDirectory = "runwisp";
      StateDirectoryMode = "0700";
      ExecStart = "${runwisp}/bin/runwisp daemon";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  services.caddy.virtualHosts.${hostName}.extraConfig = ''
    @allowed remote_ip ${allowedClients}
    handle @allowed {
      reverse_proxy 127.0.0.1:${toString port}
    }
    handle {
      respond 403
    }
  '';
}
