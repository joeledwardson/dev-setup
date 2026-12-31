#!/usr/bin/env bash
# Copy the last code saved by notification-code.service.
#
# Bound to SUPER+SHIFT+C in configs/hypr/hyprland.lua.

set -uo pipefail

codefile="$XDG_RUNTIME_DIR/last-code"

if [ ! -s "$codefile" ]; then
    notify-send -a verification-code "No code stashed" "Nothing matched since login"
    exit 0
fi

wl-copy < "$codefile"
# The listener only inspects bodies, so put the confirmation in the summary.
notify-send -a verification-code "Copied $(cat "$codefile")"
