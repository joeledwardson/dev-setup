# fuzzel menu for screenshots and screen recordings, bound to Super+X.
# Pressing Super+X while a recording is running stops it.
state_dir="${XDG_RUNTIME_DIR:-/tmp}"
state_file="$state_dir/hypr-capture.state"
record_log="$state_dir/hypr-capture.log"

if pgrep -x wf-recorder >/dev/null; then
    filepath=$(cat "$state_file" 2>/dev/null)
    # wf-recorder writes the mp4 index on SIGINT, so the file is usable after this.
    pkill -INT -x wf-recorder
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        pgrep -x wf-recorder >/dev/null || break
        sleep 0.1
    done
    rm -f "$state_file"
    notify-send "🔴 recording stopped" "${filepath:-unknown path}"
    exit 0
fi

choice=$(printf '%s\n' \
    "screenshot: area" \
    "screenshot: window" \
    "screenshot: output" \
    "record: area" \
    "record: window" \
    "record: output" \
    | fuzzel --prompt="screenshot or record" --dmenu)

if [[ -z "$choice" ]]; then
    notify-send "capture cancelled"
    exit 0
fi

target=${choice#*: }
kind=${choice%%:*}

if [[ "$kind" == "record" ]]; then
    mkdir -p "$HOME/Videos"
    filepath="$HOME/Videos/$(date -Ins).mp4"
    record_args=(-f "$filepath")

    # h264_nvenc only works with the NVIDIA driver loaded (it creates
    # /dev/nvidia0). Without it, e.g. worker207's AMD card, leave -c unset so
    # wf-recorder uses its default software h264 encoder.
    if [[ -e /dev/nvidia0 ]]; then
        record_args+=(-c h264_nvenc)
    fi

    case "$target" in
        area)
            geometry=$(slurp) || { notify-send "recording cancelled"; exit 0; }
            record_args+=(-g "$geometry")
            ;;
        window)
            # Geometry is fixed when recording starts, so moving the window
            # mid-recording keeps the old frame.
            geometry=$(hyprctl activewindow -j \
                | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
            record_args+=(-g "$geometry")
            ;;
        output)
            # wf-recorder prompts for an output when more than one monitor is
            # present unless -o names it, so always name the focused one.
            monitor=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')
            record_args+=(-o "$monitor")
            ;;
    esac

    echo "$filepath" > "$state_file"
    wf-recorder "${record_args[@]}" </dev/null > "$record_log" 2>&1 &
    sleep 0.5

    if ! pgrep -x wf-recorder >/dev/null; then
        rm -f "$state_file"
        notify-send "recording failed" "$(tail -n 3 "$record_log")"
        exit 1
    fi

    notify-send "🔴 recording → $filepath" "press Super+X again to stop"
    exit 0
fi

to_file=$(printf '%s\n' "no" "yes" | fuzzel --prompt="would you like to save to a file?" --dmenu)

if [[ -z "$to_file" ]]; then
    notify-send "screenshot cancelled"
    exit 0
fi

hyprshot_args=()

if [[ "$to_file" != 'yes' ]]; then
    hyprshot_args+=("--clipboard-only")
else
    filename="$(date -Ins).png"
    filepath="$HOME/Downloads/$filename"
    hyprshot_args+=("-o" "$HOME/Downloads" "-f" "$filename")
    notify-send "writing to downloads: $filename"
fi

if [[ "$target" == "area" ]]; then
    hyprshot_args+=("-m" "region")
else
    # pick active monitor/window
    hyprshot_args+=("-m" "$target" "-m" "active")
fi

# Prints all elements (for debugging)
echo "${hyprshot_args[@]}"

# Small delay to let the menu close and blur to clear
sleep 0.2

# hyprshot upstream bug: always exits 1 because checkRunning's `pkill hyprpicker`
# fails when freeze mode isn't used, and `set -e` propagates the error.
# See: https://github.com/Gustash/Hyprshot (last line of script + set -e)
hyprshot "${hyprshot_args[@]}" || true

if [[ "$to_file" != "yes" ]]; then
    exit
fi

if [[ ! -f "$filepath" ]]; then
    notify-send "hyprshot failed: file not created"
    exit
fi

echo -n "$filepath" | wl-copy
notify-send "path copied to clipboard"
