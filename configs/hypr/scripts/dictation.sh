#!/run/current-system/sw/bin/bash
set -eu

# Waybar can start with a minimal PATH. Match the desktop's local overrides.
export PATH="$HOME/.local/bin:/run/current-system/sw/bin:$PATH"
if command -v dictate >/dev/null; then
    exec dictate "$1"
fi

# The other desktops still use hyprwhspr.
case "$1" in
    status) cat "$HOME/.cache/hyprwhspr-rs/status.json" 2>/dev/null || echo '{}' ;;
    toggle) exec "$HOME/.config/hypr/scripts/toggle_hyprwhspr.sh" ;;
esac
