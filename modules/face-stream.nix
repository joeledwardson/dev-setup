# face-stream camera service: watches one RTSP camera, serves a view-only page at
# https://<hostName>, and posts the Filip arrival alert to Slack.
# Repo: github.com/joeledwardson/facial-recognition, docs/deployment/camera-service.md
#
# Runs from a git checkout (checkoutDir) with a uv venv, not from the Nix store:
# dlib/OpenCV wheels are hard to package, and the uv-managed Python finds its
# libraries through nix-ld. Update it with `scripts/deploy.sh` in the checkout.
#
# Secrets (camera password, Slack webhook) never go in this file:
# - environmentFile: an agenix secret with CAMERA_URL / SLACK_WEBHOOK_URL lines
# - otherwise <checkoutDir>/.env is read if present (owner-only file, not in git)
# The process exits when the camera is lost; Restart=always brings it back.
{ hostName, port, cameraUrl ? null, checkoutDir ? "/srv/face-stream", user ? "claude"
, environmentFile ? null, tailnetOnly ? false }:
{ lib, ... }:

let
  proxy = ''
    reverse_proxy 127.0.0.1:${toString port} {
      # the MJPEG picture and the results stream never end; send bytes as they come
      flush_interval -1
    }
  '';
in {
  systemd.tmpfiles.rules = [ "d ${checkoutDir} 0755 ${user} users -" ];

  systemd.services.face-stream = {
    description = "face-stream camera service (face recognition + arrival alert)";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    environment = {
      # uv's Python looks for /etc/ssl/cert.pem, which NixOS doesn't have, so HTTPS
      # to Slack failed certificate checks until pointed at the system bundle
      SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
    } // lib.optionalAttrs (cameraUrl != null) { CAMERA_URL = cameraUrl; };
    serviceConfig = {
      User = user;
      WorkingDirectory = checkoutDir;
      ExecStart = "${checkoutDir}/.venv/bin/uvicorn face_stream.api.app:create_app --factory --host 127.0.0.1 --port ${toString port} --timeout-graceful-shutdown 5";
      # "-": a missing file is fine (no Slack yet = the alert is only logged)
      EnvironmentFile = if environmentFile != null then environmentFile else "-${checkoutDir}/.env";
      # sets $STATE_DIRECTORY=/var/lib/face-stream (the alert remembers its last day there)
      StateDirectory = "face-stream";
      Restart = "always";
      RestartSec = 10;
    };
  };

  services.caddy.virtualHosts.${hostName}.extraConfig =
    if tailnetOnly then ''
      @tailnet remote_ip 100.64.0.0/10 fd7a:115c:a1e0::/48
      handle @tailnet {
        ${proxy}
      }
      handle {
        respond 403
      }
    '' else proxy;
}
