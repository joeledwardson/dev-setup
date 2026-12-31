#!/usr/bin/env bash
set -eu
share="${1:?Give the private VM exchange directory}"
mkdir -p "$share/config/hypr/wallpapers"
share=$(realpath "$share")
cd "$(dirname "$0")"/..
cp -r trial/config/. "$share/config"
cp -r configs/neru "$share/config/"
cp -r configs/hypr/scripts configs/hypr/hyprland.lua "$share/config/hypr/"
cp wallpapers/mountain.png "$share/config/hypr/wallpapers/"
cp trial/guest.sh "$share/"
