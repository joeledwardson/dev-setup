{ config, lib, pkgs, ... }:

let
  name = "port-dash.localhost";
  backend = "127.0.0.1:9999";
  sharedNginx = config.nixflix.nginx.enable or false;
  useCaddy = config.services.caddy.enable && !sharedNginx;
in {
  systemd.services.port-dash = {
    description = "Port Dash local listener dashboard";
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.git pkgs.iproute2 pkgs.tmux ]
      ++ lib.optional config.services.tailscale.enable config.services.tailscale.package;
    serviceConfig = {
      User = config.my.ssh.defaultUser;
      ExecStart = "${pkgs.python3}/bin/python3 ${../configs/bin/port-dash} --bind 127.0.0.1 --port 9999";
      Restart = "on-failure";
    };
  };

  services.caddy.virtualHosts."http://${name}" = lib.mkIf useCaddy {
    extraConfig = ''
      @remote not remote_ip 127.0.0.1 ::1
      respond @remote 403
      reverse_proxy ${backend}
    '';
  };

  services.nginx = lib.mkIf (!useCaddy) {
    enable = true;
    virtualHosts.${name} = {
      # On streaming-server, share nixflix's existing port 80 listener.
      listen = lib.mkIf (!sharedNginx) [
        { addr = "127.0.0.1"; port = 80; }
        { addr = "[::1]"; port = 80; }
      ];
      locations."/" = {
        proxyPass = "http://${backend}";
        recommendedProxySettings = true;
        extraConfig = ''
          allow 127.0.0.1;
          allow ::1;
          deny all;
        '';
      };
    };
  };
}
