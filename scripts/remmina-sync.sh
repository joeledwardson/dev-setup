#!/usr/bin/env bash
#
# Sync Remmina profiles between this repo and ~/.local/share/remmina, both ways.
#
# A profile missing on one side is copied from the other. Profiles that exist
# on both sides are never touched. Remmina names each file after the group,
# protocol, name and server, so the file name decides whether a profile exists.
#
# The repo keeps only the connection details (synced_keys). Everything else
# belongs to each machine, and Remmina rewrites it on every save.
#
set -eu

repo_dir=$(cd "$(dirname "$0")/../configs/remmina" && pwd)
local_dir=$HOME/.local/share/remmina
synced_keys='^(name|group|protocol|server|username)='

if [ -L "$local_dir" ]; then
    echo "$local_dir is still the old dotbot symlink — rm it first" >&2
    exit 1
fi

mkdir -p "$local_dir"

for repo_profile in "$repo_dir"/*.remmina; do
    # An empty directory leaves the *.remmina glob unexpanded.
    if [ ! -e "$repo_profile" ]; then
        continue
    fi

    local_profile=$local_dir/$(basename "$repo_profile")
    if [ ! -e "$local_profile" ]; then
        cp "$repo_profile" "$local_profile"
        echo "added locally: $(basename "$repo_profile")"
    fi
done

for local_profile in "$local_dir"/*.remmina; do
    if [ ! -e "$local_profile" ]; then
        continue
    fi

    repo_profile=$repo_dir/$(basename "$local_profile")
    if [ ! -e "$repo_profile" ]; then
        {
            echo "[remmina]"
            grep -E "$synced_keys" "$local_profile" | LC_ALL=C sort
        } > "$repo_profile"
        echo "added to repo: $(basename "$local_profile") — commit it"
    fi
done
