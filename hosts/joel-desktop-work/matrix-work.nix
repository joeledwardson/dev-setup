{ config, pkgs, ... }:

let
  domain = "joel-desktop-work.joels-netflix.com";
  lanAddress = "10.144.0.15";
in {
  services.matrix-synapse = {
    enable = true;
    settings = {
      server_name = domain;
      public_baseurl = "https://${domain}/";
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

  age.secrets.caddy-cloudflare-env = {
    file = ../../secrets/caddy-cloudflare-env.age;
    owner = "root";
  };

  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
      hash = "sha256-tubXIDCJnO2mvdnPlZclwDhNGaeeYLSt7lnni3+pXDo=";
    };
    environmentFile = config.age.secrets.caddy-cloudflare-env.path;
    globalConfig = ''
      acme_dns cloudflare {env.CF_API_TOKEN}
      auto_https disable_redirects
    '';
    virtualHosts.${domain}.extraConfig = "reverse_proxy localhost:8008";
  };

  systemd.services.work-matrix-dns = {
    description = "Point ${domain} at the work desktop LAN address";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.httpie pkgs.jq ];
    script = ''
      api="https://api.cloudflare.com/client/v4"
      auth="Authorization:Bearer $CF_API_TOKEN"
      zoneId=$(http --check-status --ignore-stdin GET "$api/zones" name==joels-netflix.com "$auth" | jq -r '.result[0].id')
      recordId=$(http --check-status --ignore-stdin GET "$api/zones/$zoneId/dns_records" type==A name==${domain} "$auth" | jq -r '.result[0].id // empty')
      if [ -z "$recordId" ]; then
        http --check-status --ignore-stdin POST "$api/zones/$zoneId/dns_records" "$auth" \
          type=A name=${domain} content=${lanAddress} ttl:=300 proxied:=false
      else
        http --check-status --ignore-stdin PUT "$api/zones/$zoneId/dns_records/$recordId" "$auth" \
          type=A name=${domain} content=${lanAddress} ttl:=300 proxied:=false
      fi
    '';
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = config.age.secrets.caddy-cloudflare-env.path;
    };
  };
}
