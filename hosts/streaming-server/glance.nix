{ config, pkgs, ... }:

# a reading page, separate from homepage.nix: homepage answers "where are my
# services", this answers "what's new". widget options are documented at
# https://github.com/glanceapp/glance/blob/v0.8.8/docs/configuration.md
{
  # the two kill-the-newsletter feed URLs are secrets (the repo is public, and
  # the URL doubles as the inbox address), so they arrive as an agenix-managed
  # environment file and are referenced with ${...} in the feeds below.
  # this is only the armored ciphertext, encrypted for streaming-server's host
  # key; the plaintext lives in ~/investing/.env, never in the repo.
  age.secrets.glance-investing-feeds.file = pkgs.writeText "glance-investing-feeds.age" ''
    -----BEGIN AGE ENCRYPTED FILE-----
    YWdlLWVuY3J5cHRpb24ub3JnL3YxCi0+IHNzaC1lZDI1NTE5IEtjbVVSdyAwcG1X
    TU1rZ3AzQVI4VVZvc21KSmVOZ0RTNktYVytGZmlNVzJBSmNEcW1VCk5VTUZTMDNh
    VGlMSjBVblg2NmYxcWE0ZjZLbWQvbVRqTVRFcE9PSUx5WUkKLS0tIGxwRG9VbUVT
    bFlsS1cwdlFQNU8xSmR1Y1E4ZjN5SzFCT2tINTg1M3BHSVkKyUY+WEtVqaWQOaqQ
    wcd6nFe6Yt4xjQt3veVKwuTA8ePU/60JvP5OIqpds4PDojgRx6oK6sl77kczeBTl
    vbmLE8/BDxN5AwufUWa/+A9DZvOT+0vlata7DLyfGt7xLIQUWnRn7vJd1f4uQwFr
    gLRong+T8z4aGwfWsLhgDsJiWz+npjA80U5jrjwCj4A2nnCZznMclOa7UsByUVFt
    0MgjHFSQJb4ZYsSuRvHZQMtP6ySMoYtboAKzVkH6oMhsP8p02UjAcBavCoFJ0KKK
    crIK1f9L1CnjQsUkPH++wTVs/A==
    -----END AGE ENCRYPTED FILE-----
  '';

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
              ];
            }
          ];
        }
      ];
    };
  };
}
