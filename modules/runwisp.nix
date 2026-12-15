# RunWisp dashboard and scheduler for the agent alert jobs.
# Each host picks its own task list from applications/agent-alerts, so jobs never run twice.
# Personal hosts use Tailscale. The work host supplies its office LAN range.
{ hostName, port ? 9477, user ? "claude", configDir ? ../applications/agent-alerts, configName ? "runwisp.toml"
, allowedClients ? "100.64.0.0/10 fd7a:115c:a1e0::/48" }:
{ config, pkgs, ... }:

let
  runwisp = pkgs.callPackage ../pkgs/runwisp.nix { };
  home = "/home/${user}";
in {
  environment.systemPackages = [ runwisp ];

  # TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID for the alert notifier in runwisp.toml.
  # The same bot and channel Gatus uses on streaming-server.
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
      HOME = home;
      RUNWISP_CONFIG = "${configDir}/${configName}";
      RUNWISP_DATA = "/var/lib/runwisp";
      RUNWISP_HOST = "127.0.0.1";
      RUNWISP_PORT = toString port;
      # Caddy limits this vhost to allowedClients.
      RUNWISP_AUTH = "off";
      # Trust Caddy's X-Forwarded-* headers so RunWisp sees the real client address.
      RUNWISP_TRUSTED_PROXIES = "127.0.0.1/32";
      AGENT_ALERTS_STATE_DIR = "/var/lib/runwisp/agent-alerts";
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
