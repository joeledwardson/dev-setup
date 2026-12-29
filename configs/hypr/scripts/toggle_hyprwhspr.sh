#!/run/current-system/sw/bin/bash
set -eo pipefail

# tracks the server id of the notificiation that is pinned during recording
NOTIF_ID_FILE=/tmp/hyprwhspr-recording-notif-id

# tracks the playerctl status
PLAYERCTL_ID_FILE=/tmp/hyprwhspr-playerctl-status

# if we're already recording, just stop — clear the pinned notification and bail
if [[ "$(hyprwhspr-rs record status)" == "recording" ]]; then

    # close existing notification (if exists)
    if [[ -f "$NOTIF_ID_FILE" ]]; then
        id=$(<"$NOTIF_ID_FILE")
        # replace existing notif with blank (and 1ms expire time) to kill it
        notify-send "" --replace-id="$id" --expire-time=1
        # remove ID store file
        rm -f "$NOTIF_ID_FILE"
    fi

    # restore playerctl status (if exists)
    if [[ -f "$PLAYERCTL_ID_FILE" ]]; then
        status=$(cat "$PLAYERCTL_ID_FILE")
        if [[ "$status" == "Playing" ]]; then
            playerctl play || notify-send "failed to resume player"
        fi
        # remove store file
        rm -f "$PLAYERCTL_ID_FILE"
    fi

    hyprwhspr-rs record toggle
    exit 0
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

# pause player (if playing)
if [[ "$(playerctl status)" == "Playing" ]]; then
    echo "Playing" >$PLAYERCTL_ID_FILE
    playerctl pause || notify-send "failed to pause player"
fi

# start recording session
hyprwhspr-rs record toggle
notif_id=$(notify-send -p -t 0 -u critical "🎤 dictating…" "super+u to stop")
printf '%s\n' "$notif_id" >"$NOTIF_ID_FILE"
