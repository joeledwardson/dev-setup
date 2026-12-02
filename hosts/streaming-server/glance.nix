{ config, ... }:

# a reading page, separate from homepage.nix: homepage answers "where are my
# services", this answers "what's new". widget options are documented at
# https://github.com/glanceapp/glance/blob/v0.8.8/docs/configuration.md
{
  # the two kill-the-newsletter feed URLs are secrets (the URL doubles as the
  # inbox address), so they arrive as an agenix-managed environment file and are
  # referenced with ${...} in the feeds below. the .age file is only ciphertext,
  # encrypted for streaming-server's host key, same convention as the other secrets.
  age.secrets.glance-investing-feeds.file = ../../secrets/glance-investing-feeds.age;

  services.glance = {
    enable = true;
    environmentFile = config.age.secrets.glance-investing-feeds.path;
    settings = {
      server = {
        # only caddy talks to it, see news.joels-netflix.com in caddy.nix
        host = "127.0.0.1";
        # port from 9000 + crc32("glance") % 900
        port = 9026;
        # trust caddy's X-Forwarded-* headers
        proxied = true;
      };
      pages = [
        {
          name = "News";
          columns = [
            {
              size = "full";
              widgets = [
                {
                  type = "rss";
                  title = "People";
                  style = "detailed-list";
                  # practitioners writing about agents, testing and evals, not "AI news".
                  # dex horthy / humanlayer isn't here because the blog has no feed
                  feeds = [
                    # entries only; /atom/everything/ adds every link and quote, several a day
                    { url = "https://simonwillison.net/atom/entries/"; title = "Simon Willison"; }
                    { url = "https://newsletter.kentbeck.com/feed"; title = "Kent Beck"; }
                    { url = "https://hamel.dev/index.xml"; title = "Hamel Husain"; }
                    { url = "https://eugeneyan.com/rss/"; title = "Eugene Yan"; }
                  ];
                }
                {
                  type = "rss";
                  title = "Investing";
                  style = "detailed-list";
                  feeds = [
                    { url = "\${SEA_FEED}"; title = "South East Angels"; }
                    { url = "\${FOUNDERCAL_FEED}"; title = "foundercal"; }
                    { url = "https://ukbaa.org.uk/news/feed"; title = "UKBAA"; }
                  ];
                }
              ];
            }
            {
              size = "full";
              widgets = [
                { type = "hacker-news"; }
                {
                  type = "lobsters";
                  # glance always sorts tag-filtered lobsters by hot
                  tags = [ "ai" "practices" "testing" ];
                }
              ];
            }
            {
              size = "small";
              widgets = [
                {
                  # one line per repo: the latest release, prereleases skipped by default
                  type = "releases";
                  repositories = [
                    "element-hq/element-x-android"
                    "element-hq/element-x-ios"
                    "zed-industries/zed"
                  ];
                }
                {
                  # the releases widget can't read addons.mozilla.org, so ask its API directly.
                  # WASD Navigator is blocked in firefox (nixos-extended-desktop.nix) until a
                  # version stops swallowing keys while toggled off; 0.9.2 was the last checked
                  type = "custom-api";
                  title = "WASD Navigator";
                  title-url = "https://addons.mozilla.org/en-US/firefox/addon/wasd-navigator/versions/";
                  cache = "1d";
                  url = "https://addons.mozilla.org/api/v5/addons/addon/wasd-navigator/versions/?page_size=1";
                  template = ''
                    <div class="flex justify-between">
                      <span class="color-highlight">{{ .JSON.String "results.0.version" }}</span>
                      <span {{ .JSON.String "results.0.file.created" | parseTime "RFC3339" | toRelativeTime }}></span>
                    </div>
                    <p class="size-h6">{{ .JSON.String "results.0.release_notes.en-US" }}</p>
                  '';
                }
                {
                  # Go telegram bridge + unified mautrix modules; once merged, telegram double
                  # puppeting matches the other bridges (ADR-011). Targets 27.05, our modules are on 26.05
                  type = "custom-api";
                  title = "mautrix nixpkgs PR";
                  title-url = "https://github.com/NixOS/nixpkgs/pull/581772";
                  cache = "1d";
                  url = "https://api.github.com/repos/NixOS/nixpkgs/pulls/581772";
                  template = ''
                    <div class="flex justify-between">
                      <span class="color-highlight">{{ if .JSON.Bool "merged" }}merged{{ else }}{{ .JSON.String "state" }}{{ end }}</span>
                      <span {{ .JSON.String "updated_at" | parseTime "RFC3339" | toRelativeTime }}></span>
                    </div>
                    <p class="size-h6">{{ .JSON.String "title" }}</p>
                  '';
                }
              ];
            }
          ];
        }
      ];
    };
  };
}
