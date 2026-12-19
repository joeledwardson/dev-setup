# home dev services on the tailnet: paseo, pages, RunWisp agent alerts, OpenKnowledge and the usage dashboard
# this box points its own DNS records at its tailscale IP and gets its own certs, so nothing here depends on streaming-server
{ pkgs, lib, config, ... }:

let
  pagesHostName = "dev-pages.joels-netflix.com";
  paseoHostName = "dev-paseo.joels-netflix.com";
  usageHostName = "dev-usage.joels-netflix.com";
  portDashHostName = "dev-port-dash.joels-netflix.com";
  dashboard = pkgs.callPackage ../../pkgs/opencode-dashboard.nix { };
  wispHostName = "dev-wisp.joels-netflix.com";
  openKnowledgeHostName = "dev-openknowledge.joels-netflix.com";
  # face-stream camera service (trial of the worker207 setup, Joel's USB camera via jollof-home)
  cameraHostName = "camera.joels-netflix.com";
  # the docs folder openknowledge treats as its project
  docsDir = "/home/claude/openknowledge";
  hostNames = [ pagesHostName paseoHostName usageHostName wispHostName openKnowledgeHostName portDashHostName cameraHostName ];
in {
  imports = [
    (import ../../modules/pages.nix { hostName = pagesHostName; })
    (import ../../modules/port-dash-remote.nix { hostName = portDashHostName; })
    # port from 9000 + crc32("paseo") % 900
    (import ../../modules/paseo.nix { hostName = paseoHostName; port = 9810; user = "claude"; desktop = true; })
    (import ../../modules/runwisp.nix { hostName = wispHostName; port = 9477; user = "claude"; })
    # port from 9000 + crc32("open-knowledge") % 900
    (import ../../modules/open-knowledge.nix { hostName = openKnowledgeHostName; port = 9573; vaultDir = docsDir; user = "claude"; })
    # port from 9000 + crc32("face-stream-service") % 900; Slack webhook from /srv/face-stream/.env for now
    (import ../../modules/face-stream.nix { hostName = cameraHostName; port = 9647; cameraUrl = "rtsp://192.168.1.108:8554/stream"; tailnetOnly = true; })
  ];

  # these names only resolve inside the tailnet. let's encrypt can't reach a 100.x address,
  # so certs come via the DNS-01 challenge (cloudflare plugin + token)
  # holds CF_API_TOKEN (zone read + DNS edit). systemd reads it as root, so caddy doesn't need to own it
  age.secrets.caddy-cloudflare-env.file = ../../secrets/caddy-cloudflare-env.age;

  services.caddy = {
    enable = true;
    package = pkgs.callPackage ../../pkgs/caddy-cloudflare.nix { };
    environmentFile = config.age.secrets.caddy-cloudflare-env.path;
    # https://caddyserver.com/docs/caddyfile/options#acme-dns
    globalConfig = ''
      acme_dns cloudflare {env.CF_API_TOKEN}
    '';
  };

  # the `*` wildcard points at streaming-server, so point this box's names at its own tailscale IP.
  # runs every boot, so it follows the IP if the box ever rejoins the tailnet
  systemd.services.self-dns = {
    description = "point dev-box's names at its tailscale IP";
    wantedBy = [ "multi-user.target" ];
    after = [ "tailscaled.service" "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ config.services.tailscale.package (pkgs.callPackage ../../pkgs/cloudflare-upsert-a.nix { }) ];
    script = ''
      # fails until tailscale is logged in, Restart below retries
      tailscaleIp=$(tailscale ip -4)

      # not proxied: cloudflare's proxy can't reach a 100.x address
      for recordName in ${lib.concatStringsSep " " hostNames}; do
        cloudflare-upsert-a joels-netflix.com "$recordName" "$tailscaleIp"
      done
    '';
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = config.age.secrets.caddy-cloudflare-env.path;
      Restart = "on-failure";
      RestartSec = 30;
    };
  };

  # Read the session files written by the agents running as claude.
  systemd.services.opencode-dashboard = {
    description = "Coding agent sessions and tool calls";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      User = "claude";
      ExecStart = "${dashboard}/bin/opencode-dashboard web --host 127.0.0.1 --port 7450 --no-open --allowed-hosts ${usageHostName}";
      Restart = "on-failure";
    };
  };

  services.caddy.virtualHosts.${usageHostName}.extraConfig = ''
    @tailnet remote_ip 100.64.0.0/10 fd7a:115c:a1e0::/48
    handle @tailnet {
      # The dashboard compares Origin with the HTTP connection from Caddy.
      @dashboardOrigin header Origin https://${usageHostName}
      request_header @dashboardOrigin Origin http://${usageHostName}
      reverse_proxy 127.0.0.1:7450
    }
    handle {
      respond 403
    }
  '';
}
