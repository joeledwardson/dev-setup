#!/usr/bin/env bash
# This script runs as the unprivileged desktop user inside the isolated guest.
export PATH="$HOME/.local/bin:/run/current-system/sw/bin:$PATH"
cd "$HOME"
mkdir -p .local/bin Videos Downloads
dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP
noctalia > /tmp/shared/shell.log 2>&1 &
neru launch > /tmp/shared/neru.log 2>&1 &
nm-applet --indicator > /tmp/shared/applet.log 2>&1 &
wait
