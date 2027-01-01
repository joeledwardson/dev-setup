#!/run/current-system/sw/bin/bash
set -eu

# Match the desktop's local overrides when invoked by the shell service.
export PATH="$HOME/.local/bin:/run/current-system/sw/bin:$PATH"
if ! command -v dictate >/dev/null; then
    case "$1" in
        status) echo '{"class":"unavailable"}' ;;
        toggle) notify-send "Dictation unavailable" "dictate is not installed on this host." ;;
    esac
    exit 0
fi

if [[ "$1" != "toggle" ]]; then
    exec dictate "$1"
fi

# Remembers that this script paused a player, so stopping can resume it.
PAUSED_MEDIA_FILE="$XDG_RUNTIME_DIR/dictation-paused-media"

# Stopping: resume the player if we paused it, then let dictate transcribe.
if [[ "$(dictate status)" == *'"class":"active"'* ]]; then
    if [[ -f "$PAUSED_MEDIA_FILE" ]]; then
        rm -f "$PAUSED_MEDIA_FILE"
        playerctl play || notify-send "failed to resume player"
    fi
    exec dictate toggle
fi

# A mic can send silence while it starts up. Check the system mute flag.
if ! volume=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@); then
    notify-send "no microphone available" "check the default audio input"
    exit 1
fi
if [[ "$volume" == *"[MUTED]"* ]]; then
    notify-send "mic is muted" "unmute the microphone in sound settings"
    exit 0
fi

# The SoloCast's physical mute sends zero samples without changing the system flag.
if [[ "$(wpctl inspect @DEFAULT_AUDIO_SOURCE@)" == *SoloCast* ]]; then
    if ! nonzero_bytes=$(arecord -q -t raw -f S16_LE -r 16000 -c1 --samples=3200 | tr -d '\000' | wc -c); then
        notify-send "failed to test microphone"
        exit 1
    fi
    if (( nonzero_bytes == 0 )); then
        notify-send "mic is muted" "tap the top of the mic to unmute"
        exit 0
    fi
fi

# Starting: pause the player if it is playing.
if [[ "$(playerctl status 2>/dev/null || true)" == "Playing" ]]; then
    touch "$PAUSED_MEDIA_FILE"
    playerctl pause || notify-send "failed to pause player"
fi

# The first toggle keeps running as the dictate app, so exec it last.
exec dictate toggle
