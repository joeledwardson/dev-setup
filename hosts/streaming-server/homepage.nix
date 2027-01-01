{ ... }:

let
  domain = "joels-netflix.com";

  # every tile is just a link, so name + icon is all a service needs. tiles can also
  # carry a `widget` block that polls the app's own api for live stats (queue depth,
  # who's streaming), but that needs each app's api key, so none of these have one.
  link = { name, icon, description, path ? "" }: {
    ${name} = {
      href = "https://${name}.${domain}${path}";
      inherit icon description;
    };
  };
in {
  services.homepage-dashboard = {
    enable = true;

    # 8080 and 8081 are taken by the mautrix bridges, 8082 is free
    listenPort = 8082;

    # homepage rejects requests whose Host header isn't listed here, so the caddy
    # vhost name has to appear or every page comes back blank
    allowedHosts = "${domain},home.${domain}";

    settings = {
      title = "joels-netflix";
      theme = "dark";
      # groups render in this order; anything not named here gets appended
      layout = {
        Media = { style = "row"; columns = 4; };
        Apps = { style = "row"; columns = 3; };
        Infra = { style = "row"; columns = 3; };
        Coding = { style = "row"; columns = 3; };
      };
    };

    # the page has no heading of its own, `title` only sets the browser tab, so the
    # text across the top has to come from the greeting widget
    widgets = [
      { greeting = { text_size = "3xl"; text = "Joels Home Lab"; }; }
    ];

    # make the matrix card's address look like a box to copy from. user-select: all
    # means one click (or a long press on a phone) selects the whole address.
    # homepage puts data-name on every card, so this only touches the matrix one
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

    # groups match the ones in gatus.nix so both dashboards sort things the same way.
    # icon names come from https://github.com/homarr-labs/dashboard-icons
    services = [
      {
        Media = [
          (link { name = "jellyfin"; icon = "jellyfin.svg"; description = "watch"; })
          (link { name = "seerr"; icon = "jellyseerr.svg"; description = "request"; })
          (link { name = "sonarr"; icon = "sonarr.svg"; description = "tv"; })
          (link { name = "radarr"; icon = "radarr.svg"; description = "films"; })
          (link { name = "lidarr"; icon = "lidarr.svg"; description = "music"; })
          (link { name = "prowlarr"; icon = "prowlarr.svg"; description = "indexers"; })
          (link { name = "sabnzbd"; icon = "sabnzbd.svg"; description = "downloads"; })
        ];
      }
      {
        Apps = [
          (link { name = "photos"; icon = "immich.svg"; description = "camera roll"; })
          (link { name = "news"; icon = "glance.svg"; description = "feeds and releases"; })
          (link { name = "trilium"; icon = "trilium.svg"; description = "notes and canvases"; })
          (link { name = "dev-openknowledge"; icon = "mdi-book-open-page-variant-#34d399"; description = "docs workspace on dev-box"; })
          (link { name = "sparky"; icon = "sparky-fitness.png"; description = "food log"; })
          (link { name = "exercises"; icon = "mdi-dumbbell"; description = "exercise history"; })
          # not a link: synapse has no web ui, the address gets typed into element's
          # server picker. homepage can't copy to the clipboard, so the card just shows
          # the address as text to select
          {
            matrix = {
              icon = "matrix-synapse.svg";
              description = "matrix.${domain}";
            };
          }
        ];
      }
      {
        Infra = [
          (link { name = "gatus"; icon = "gatus.svg"; description = "uptime"; })
          (link { name = "beszel"; icon = "beszel.svg"; description = "host metrics"; })
          { local-port-dash = { href = "http://port-dash.localhost/"; icon = "mdi-lan-connect"; description = "ports on this device"; }; }
          (link { name = "streaming-port-dash"; icon = "mdi-lan-connect"; description = "ports on streaming-server"; })
          (link { name = "dev-port-dash"; icon = "mdi-lan-connect"; description = "ports on dev-box"; })
        ];
      }
      {
        # the dev-* ones are hosted on dev-box, which sets up its own DNS records and certs.
        # none of these apps has an upstream icon, so they use material design icons;
        # a `-#rrggbb` suffix colours an mdi icon, otherwise it renders plain grey
        Coding = [
          (link { name = "streaming-paseo"; icon = "mdi-robot-happy-outline-#a78bfa"; description = "coding agents on streaming-server"; })
          (link { name = "dev-paseo"; icon = "mdi-robot-happy-outline-#a78bfa"; description = "coding agents on dev-box"; })
          (link { name = "dev-usage"; icon = "mdi-chart-timeline-variant-#38bdf8"; description = "agent sessions and tool calls on dev-box"; })
          (link { name = "dev-wisp"; icon = "mdi-bell-ring-#fbbf24"; description = "scheduled agent alerts on dev-box"; })
          (link { name = "dev-pages"; icon = "mdi-web-#f472b6"; description = "html pages on dev-box"; })
        ];
      }
    ];
  };
}
