#!/usr/bin/env bash
# Lock the screen with Matrix rain behind the password ring.
#
# swaylock-plugin runs `neo` in alacritty on every monitor as the background.
# windowtolayer turns the normal alacritty window into a background layer.
# The ring and colours come from ~/.config/swaylock/config. Its image= line is
# ignored whenever --command-each is given.
# https://github.com/mstoeckl/swaylock-plugin
#
# Plain `swaylock -f` stays installed as a fallback if this ever breaks.

# Starting a second locker while one is already running makes Hyprland
# refuse it, so do nothing if one is already up.
if pidof swaylock-plugin >/dev/null; then
    exit 0
fi

exec swaylock-plugin -f --command-each 'windowtolayer -- alacritty -e neo'
