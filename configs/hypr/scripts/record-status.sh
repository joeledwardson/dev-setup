#!/run/current-system/sw/bin/bash
# Waybar module for the screen recorder started by the Super+X menu.
# Emits an empty pill when idle, so the red one only shows while capturing.

# Waybar hands custom modules a minimal PATH (pgrep and friends are missing),
# so point at the system profile directly, like waybar-focus.sh does.
export PATH="/run/current-system/sw/bin:${HOME}/.nix-profile/bin:${PATH}"

state_file="${XDG_RUNTIME_DIR:-/tmp}/hypr-capture.state"

if pgrep -x wf-recorder >/dev/null && [[ -s "$state_file" ]]; then
    filepath=$(cat "$state_file")
    printf '{"text":"󰑊","class":"recording","tooltip":"%s"}\n' "$filepath"
else
    printf '{"text":"","class":"idle"}\n'
fi
