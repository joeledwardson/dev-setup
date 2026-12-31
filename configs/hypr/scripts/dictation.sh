#!/run/current-system/sw/bin/bash
set -eu

# Match the desktop's local overrides when invoked by the shell service.
export PATH="$HOME/.local/bin:/run/current-system/sw/bin:$PATH"
if command -v dictate >/dev/null; then
    exec dictate "$1"
fi

if ! command -v hyprwhspr-rs >/dev/null; then
    case "$1" in
        status) echo '{"class":"unavailable"}' ;;
        toggle) notify-send "Dictation unavailable" "No dictation service is configured on this host." ;;
    esac
    exit 0
fi

case "$1" in
    status) printf '%s\n' "$(cat "$HOME/.cache/hyprwhspr-rs/status.json" 2>/dev/null || echo '{}')" ;;
    toggle) exec "$HOME/.config/hypr/scripts/toggle_hyprwhspr.sh" ;;
esac
