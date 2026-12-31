{ pkgs, user }:
# Feed the existing shortcut from notification bodies without running SwayNC.
{
  description = "Remember the latest verification code for Super+Shift+C";
  wantedBy = [ "default.target" ];
  unitConfig.ConditionUser = user;
  serviceConfig = {
    Restart = "on-failure";
    UMask = "0077";
  };
  path = [ pkgs.systemd pkgs.jq pkgs.gnugrep pkgs.coreutils ];
  script = ''
    set -o pipefail
    busctl --user --json=short monitor \
      --match="type='method_call',path='/org/freedesktop/Notifications',interface='org.freedesktop.Notifications',member='Notify'" |
      jq --unbuffered --raw-output0 '.payload.data[4] | strings' |
      while IFS= read -r -d "" body; do
        SWAYNC_BODY="$body" ${pkgs.bash}/bin/bash ${../configs/swaync/stash-code.sh}
      done
  '';
}
