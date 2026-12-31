{ pkgs }:
{
  description = "Remember the latest verification code for Super+Shift+C";
  partOf = [ "graphical-session.target" ];
  serviceConfig = {
    Restart = "on-failure";
    UMask = "0077";
  };
  path = [ pkgs.systemd pkgs.jq ];
  script = ''
    set -o pipefail
    # The fifth argument of Notify is the body. Ignore titles (including our
    # own copy confirmation) and keep the first standalone 4–8 digit code.
    busctl --user --json=short monitor \
      --match="type='method_call',path='/org/freedesktop/Notifications',interface='org.freedesktop.Notifications',member='Notify'" |
      jq --unbuffered -r '.payload.data[4] | strings | match("\\b[0-9]{4,8}\\b").string' |
      while IFS= read -r code; do
        printf '%s' "$code" > "$XDG_RUNTIME_DIR/last-code"
      done
  '';
}
