# caddy with the cloudflare DNS plugin, for DNS-01 certs on names the internet can't reach
# used by every host running caddy, so the plugin version and hash bump in one place
{ caddy }:

caddy.withPlugins {
  plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
  hash = "sha256-tubXIDCJnO2mvdnPlZclwDhNGaeeYLSt7lnni3+pXDo=";
}
