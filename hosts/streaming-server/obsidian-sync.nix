{ config, ... }:
# CouchDB as the backend for Obsidian's "Self-hosted LiveSync" plugin. The vault
# itself lives on each client (plain markdown); this box only relays changes, so
# losing it costs nothing but a resync. Reached at https://notes.joels-netflix.com
# (vhost in caddy.nix) so iOS accepts the certificate with no CA install.
{
  # An INI fragment holding [admins] notes = <password>, kept as a file rather
  # than services.couchdb.adminPass so the password never lands in the nix store.
  age.secrets.couchdb-notes-admin = {
    file = ../../secrets/couchdb-notes-admin.age;
    owner = "couchdb";
    mode = "0400";
  };

  services.couchdb = {
    enable = true;
    extraConfigFiles = [ config.age.secrets.couchdb-notes-admin.path ];

    extraConfig = {
      couchdb = {
        single_node = true;
        # 8MB default is fine for text; only note attachments need the headroom
        max_document_size = 52428800;
      };
      chttpd = {
        enable_cors = true;
        require_valid_user = true;
        max_http_request_size = 67108864;
      };
      chttpd_auth.require_valid_user = true;
      httpd.WWW_Authenticate = ''Basic realm="couchdb"'';
      # without this the plugin fails with an opaque CORS error: the desktop app
      # requests from app://obsidian.md and ios from capacitor://localhost
      cors = {
        credentials = true;
        origins = "app://obsidian.md,capacitor://localhost";
        headers = "accept, authorization, content-type, origin, referer";
      };
    };
  };
}
