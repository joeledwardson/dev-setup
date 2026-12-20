# face-stream camera service: watches one RTSP camera, serves a view-only page at
# https://<hostName>, and posts the Filip arrival alert to Slack.
# Repo: github.com/joeledwardson/facial-recognition, docs/deployment/camera-service.md
#
# Runs from a git checkout (checkoutDir) with a uv venv, not from the Nix store:
# dlib/OpenCV wheels are hard to package, and the uv-managed Python finds its
# libraries through nix-ld. Update it with `scripts/deploy.sh` in the checkout.
#
# The Slack webhook lives in /srv/face-stream/.env.
# The process exits when the camera is lost; Restart=always brings it back.
{ hostName, tailnet }:
{ ... }:

let
  # 9000 + crc32("face-stream-service") % 900
  port = 9647;
  checkoutDir = "/srv/face-stream";
  proxy = ''
    reverse_proxy 127.0.0.1:${toString port} {
      # the MJPEG picture and the results stream never end; send bytes as they come
      flush_interval -1
    }
  '';
in {
  systemd.tmpfiles.rules = [ "d ${checkoutDir} 0755 claude users -" ];

  systemd.services.face-stream = {
    description = "face-stream camera service (face recognition + arrival alert)";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    environment = {
      # uv's Python looks for /etc/ssl/cert.pem, which NixOS doesn't have, so HTTPS
      # to Slack failed certificate checks until pointed at the system bundle
      SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
      # Joel's USB camera via jollof-home
      CAMERA_URL = "rtsp://192.168.1.108:8554/stream";
    };
    serviceConfig = {
      User = "claude";
      WorkingDirectory = checkoutDir;
      ExecStart = "${checkoutDir}/.venv/bin/uvicorn face_stream.api.app:create_app --factory --host 127.0.0.1 --port ${toString port} --timeout-graceful-shutdown 5";
      # "-": a missing file is fine (no Slack yet = the alert is only logged)
      EnvironmentFile = "-${checkoutDir}/.env";
      # sets $STATE_DIRECTORY=/var/lib/face-stream (the alert remembers its last day there)
      StateDirectory = "face-stream";
      Restart = "always";
      RestartSec = 10;
    };
  };

  services.caddy.virtualHosts.${hostName}.extraConfig = ''
    @tailnet remote_ip ${tailnet}
    handle @tailnet {
      ${proxy}
    }
    handle {
      respond 403
    }
  '';
}
