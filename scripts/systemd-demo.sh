#!/usr/bin/env bash
#
# Shows a systemd service, timer and socket working, using your own user
# manager (no sudo). Run it from an empty directory:
#
#   cd "$(mktemp -d)" && ~/dev-setup/scripts/systemd-demo.sh
#
# The unit files are left in that directory to read. systemd forgets them on exit.
set -euo pipefail

PORT=8888

if [ -n "$(ls -A)" ]; then
  echo "Run this from an empty directory: it writes its files to the current one." >&2
  exit 1
fi

if (exec 3<>"/dev/tcp/127.0.0.1/$PORT") 2>/dev/null; then
  echo "Port $PORT is already in use:" >&2
  ss -ltnp "sport = :$PORT" >&2
  exit 1
fi

cleanup() {
  systemctl --user stop systemd-demo-timer.timer systemd-demo-socket.socket 2>/dev/null || true
  systemctl --user --runtime disable \
    systemd-demo-home.service \
    systemd-demo-hello.service \
    systemd-demo-timer.timer \
    systemd-demo-socket.socket \
    systemd-demo-socket@.service 2>/dev/null || true
  systemctl --user daemon-reload
}

echo "== Writing unit files to $PWD"

cat > systemd-demo-home.service <<UNIT
[Unit]
Description=Demo: two ways to get the home directory

[Service]
Type=oneshot
# %h is filled in by systemd. \$HOME is filled in by the shell.
ExecStart=/bin/sh -c 'echo "from systemd: %h, from the shell: \$HOME"'
# without this, output goes to the journal (journalctl --user -u systemd-demo-home)
StandardOutput=append:$PWD/home.log
UNIT

cat > hello.sh <<'SCRIPT'
#!/usr/bin/env bash
echo "$(date): Hello World! The service is running." >> "$(dirname "$0")/hello.log"
SCRIPT
chmod +x hello.sh

cat > systemd-demo-hello.service <<UNIT
[Unit]
Description=Demo: run a script once

[Service]
Type=oneshot
ExecStart="$PWD/hello.sh"
UNIT

cat > systemd-demo-timer.timer <<'UNIT'
[Unit]
Description=Demo: run the hello service every 5 seconds

[Timer]
OnCalendar=*:*:0/5
# the default accuracy is 1 minute, too loose for a 5 second timer
AccuracySec=100ms
# without this, a timer starts the service that shares its name
Unit=systemd-demo-hello.service
UNIT

cat > systemd-demo-socket.socket <<UNIT
[Unit]
Description=Demo: listen on a port

[Socket]
ListenStream=127.0.0.1:$PORT
# this is the magic! each connection starts its own systemd-demo-socket@.service
Accept=yes
UNIT

cat > systemd-demo-socket@.service <<'UNIT'
[Unit]
Description=Demo: echo back whatever the connection sends

[Service]
ExecStart=/bin/sh -c 'echo "Hello from systemd socket %i"; cat'
StandardInput=socket
StandardOutput=socket
UNIT

ls -1

trap cleanup EXIT
# --runtime puts the links under /run, so a reboot clears them even if cleanup fails
systemctl --user --runtime link "$PWD"/systemd-demo-*

echo
echo "== Service: start it once and read its output"
systemctl --user start systemd-demo-home.service
cat home.log

echo
echo "== Timer: wait 12 seconds, it should fire at least twice"
systemctl --user start systemd-demo-timer.timer
systemctl --user list-timers systemd-demo-timer.timer --no-pager
sleep 12
systemctl --user stop systemd-demo-timer.timer
cat hello.log

echo
echo "== Socket: nothing is running yet, connecting starts the service"
systemctl --user start systemd-demo-socket.socket
exec 3<>"/dev/tcp/127.0.0.1/$PORT"
read -r -t 5 greeting <&3
echo "received: $greeting"
echo "are you there?" >&3
read -r -t 5 reply <&3
echo "sent 'are you there?', received: $reply"
systemctl --user list-units 'systemd-demo-socket@*' --no-pager
exec 3>&-

echo
echo "== Done. Removing the units from systemd, files stay in $PWD"
