#!/run/current-system/sw/bin/bash
# Noctalia displays the recording indicator while Super+X capture is active.
export PATH="/run/current-system/sw/bin:${HOME}/.nix-profile/bin:${PATH}"

state_file="${XDG_RUNTIME_DIR:-/tmp}/hypr-capture.state"

if pgrep -x wf-recorder >/dev/null && [[ -s "$state_file" ]]; then
    filepath=$(cat "$state_file")
    printf '{"text":"󰑊","class":"recording","tooltip":"%s"}\n' "$filepath"
else
    printf '{"text":"","class":"idle"}\n'
fi
