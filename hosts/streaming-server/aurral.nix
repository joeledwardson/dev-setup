{ config, ... }:

let
  port = (builtins.fromTOML (builtins.readFile ../../.registered-ports.toml)).aurral;
  hostname = "aurral.joels-netflix.com";
  stateDir = "${config.nixflix.stateDir}/aurral";
  musicDir = "${config.nixflix.mediaDir}/music";
in {
  virtualisation.oci-containers = {
    backend = "docker";
    containers.aurral = {
      image = "ghcr.io/lklynet/aurral:3.3.0@sha256:8804166fbf0131594d357c0474794d2428100dc9e5055d026bbc7c90e2343c32";
      ports = [ "127.0.0.1:${toString port}:3001" ];
      environment = {
        PUID = "1000";
        PGID = toString config.users.groups.media.gid;
        LIBRARY_FOLDER = "/data";
        FILE_BROWSE_ROOTS = "/data,/music";
        AURRAL_PUBLIC_URL = "https://${hostname}";
      };
      volumes = [
        "${stateDir}/config:/config"
        "${stateDir}/library:/data"
        "${musicDir}:/music:ro"
      ];
      extraOptions = [ "--add-host=host.docker.internal:host-gateway" ];
    };
  };

  systemd.services.docker-aurral = {
    after = [ "nixflix-setup-dirs.service" ];
    requires = [ "nixflix-setup-dirs.service" ];
    unitConfig.RequiresMountsFor = [ stateDir musicDir ];
  };

  services.caddy.virtualHosts."${hostname}".extraConfig =
    "reverse_proxy 127.0.0.1:${toString port}";
}
