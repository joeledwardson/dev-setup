# work services on the office LAN, at https://<name>.joels-stuff.co.uk
# public DNS points the domain and *.domain at this box's static office IP,
# so these only load from inside the office network. no Tailscale involved
{ pkgs, config, ... }:

let
  work = import ../../modules/work-network.nix;
  domain = work.domain;
  pagesHostName = "pages.${domain}";
  paseoHostName = "paseo.${domain}";
  beszelHostName = "beszel.${domain}";
  portDashHostName = "worker207-port-dash.${domain}";
  wispHostName = "wisp.${domain}";
  # port from 9000 + crc32("homepage") % 900
  homepagePort = 9510;
  # port from 9000 + crc32("beszel") % 900
  beszelPort = 9602;
in {
  imports = [
    (import ../../modules/pages.nix { hostName = pagesHostName; user = "claude"; })
    (import ../../modules/port-dash-remote.nix { hostName = portDashHostName; allowedClients = "10.144.0.0/16"; })
    # port from 9000 + crc32("paseo") % 900
    (import ../../modules/paseo.nix { hostName = paseoHostName; port = 9810; user = "claude"; desktop = true; })
    # port from 9000 + crc32("runwisp") % 900. only the worker207 task list, dev-box runs the rest
    (import ../../modules/runwisp.nix {
      hostName = wispHostName;
      port = 9445;
      user = "claude";
      configFile = "${../../applications/agent-alerts}/worker207.toml";
      allowedClients = "10.144.0.0/16";
    })
  ];

  # certs come via the DNS-01 challenge with the work Cloudflare token
  # holds CF_API_TOKEN (zone read + DNS edit on the work domain). systemd reads it as root
  age.secrets.work-cloudflare-env.file = ../../secrets/work-cloudflare-env.age;

  services.caddy = {
    enable = true;
    package = pkgs.callPackage ../../pkgs/caddy-cloudflare.nix { };
    environmentFile = config.age.secrets.work-cloudflare-env.path;
    # https://caddyserver.com/docs/caddyfile/options#acme-dns
    globalConfig = ''
      acme_dns cloudflare {env.CF_API_TOKEN}
    '';
  };

  # the IP is static, so this only does anything the first time or if it changes.
  # named records (e.g. matrix. in joel-desktop-work/matrix-work.nix) beat the wildcard
  systemd.services.work-dns = {
    description = "point ${domain} and *.${domain} at ${work.worker207}";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ (pkgs.callPackage ../../pkgs/cloudflare-upsert-a.nix { }) ];
    # not proxied: cloudflare's proxy can't reach a private address
    script = ''
      cloudflare-upsert-a ${domain} ${domain} ${work.worker207}
      cloudflare-upsert-a ${domain} '*.${domain}' ${work.worker207}
    '';
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = config.age.secrets.work-cloudflare-env.path;
      Restart = "on-failure";
      RestartSec = 30;
    };
  };

  # Beszel hub for work devices. agents connect to https://beszel.<domain>
  services.beszel.hub = {
    enable = true;
    host = "127.0.0.1";
    port = beszelPort;
    # used for the system links in alert notifications; defaults to localhost
    environment.APP_URL = "https://${beszelHostName}";
  };
  services.caddy.virtualHosts.${beszelHostName}.extraConfig = "reverse_proxy 127.0.0.1:${toString beszelPort}";

  # landing page at the bare domain, links only.
  # icon names come from https://github.com/homarr-labs/dashboard-icons
  services.homepage-dashboard = {
    enable = true;
    listenPort = homepagePort;
    # homepage rejects requests whose Host header isn't listed here
    allowedHosts = domain;
    settings = {
      title = "work";
      theme = "dark";
    };
    widgets = [
      { greeting = { text_size = "3xl"; text = "Work"; }; }
    ];
    # matrix card's address as a box to copy from, same as streaming-server/homepage.nix.
    # user-select: all means one click selects the whole address
    customCSS = ''
      li.service[data-name="matrix"] .service-description {
        font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
        border: 1px dashed currentColor;
        border-radius: 0.375rem;
        padding: 0.25rem 0.5rem;
        margin-top: 0.25rem;
        -webkit-user-select: all;
        user-select: all;
        cursor: text;
      }
    '';
    services = [
      {
        Work = [
          { paseo = { href = "https://${paseoHostName}"; icon = "mdi-robot-happy-outline-#a78bfa"; description = "coding agents on worker207"; }; }
          { pages = { href = "https://${pagesHostName}"; icon = "mdi-web-#f472b6"; description = "html pages on worker207"; }; }
          { beszel = { href = "https://${beszelHostName}"; icon = "beszel.svg"; description = "work host metrics"; }; }
          { wisp = { href = "https://${wispHostName}"; icon = "mdi-bell-ring-#fbbf24"; description = "scheduled alerts on worker207"; }; }
          { local-port-dash = { href = "http://port-dash.localhost/"; icon = "mdi-lan-connect"; description = "ports on this device"; }; }
          { worker207-port-dash = { href = "https://${portDashHostName}"; icon = "mdi-lan-connect"; description = "ports on worker207"; }; }
          # not a link: synapse has no web ui, the address gets typed into a client's homeserver box.
          # served by joel-desktop-work (hosts/joel-desktop-work/matrix-work.nix)
          { matrix = { icon = "matrix-synapse.svg"; description = "https://matrix.${domain}"; }; }
        ];
      }
    ];
  };
  services.caddy.virtualHosts.${domain}.extraConfig = "reverse_proxy 127.0.0.1:${toString homepagePort}";
}
