#!/usr/bin/env bash
# =============================================================================
# screen-record.sh — Toggle screen recording with gpu-screen-recorder
#
# Usage:
#   screen-record.sh region   # Select area to record (or stop if active)
#   screen-record.sh screen   # Record full screen (or stop if active)
# =============================================================================

RECORDING_DIR="$HOME/Videos/Recordings"
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/gpu-screen-recorder.pid"     # pid, then the output file

mkdir -p "$RECORDING_DIR"

# False when nothing was being recorded.
stop_recording() {
    [[ -f "$PIDFILE" ]] || return 1
    local pid file clean=false
    { read -r pid; read -r file; } < "$PIDFILE"
    if kill -INT "$pid" 2>/dev/null; then
        # It writes the index of the file now; a long recording needs a while.
        for _ in {1..100}; do
            kill -0 "$pid" 2>/dev/null || { clean=true; break; }
            sleep 0.1
        done
        if ! $clean; then
            kill -TERM "$pid" 2>/dev/null
            sleep 1
            kill -KILL "$pid" 2>/dev/null
        fi
    fi
    rm -f "$PIDFILE"

    if $clean && [[ -s "$file" ]]; then
        notify-send --app-name="Recording" -t 3000 "󰻃 Recording saved" "$file"
    elif [[ -s "$file" ]]; then
        notify-send --app-name="Recording" -u critical "Recording ended early" "It may not play: $file"
    else
        notify-send --app-name="Recording" -u critical "Recording failed" "No file was written"
    fi
}

# If already recording, stop regardless of mode
if stop_recording; then
    exit 0
fi

FILENAME="Recording_$(date '+%Y-%m-%d_%H-%M-%S').mp4"
FILEPATH="$RECORDING_DIR/$FILENAME"

# start <what> <recorder options>...
start() {
    local what="$1" pid; shift
    gpu-screen-recorder "$@" -f 60 -a default_output -o "$FILEPATH" &
    pid=$!
    printf '%s\n' "$pid" "$FILEPATH" > "$PIDFILE"
    disown
    # Bad options or no encoder: it exits at once.
    sleep 0.5
    if kill -0 "$pid" 2>/dev/null; then
        notify-send --app-name="Recording" --transient -t 2000 "󰑊 Recording $what" "Press bind again to stop"
    else
        rm -f "$PIDFILE"
        notify-send --app-name="Recording" -u critical "Recording failed" "gpu-screen-recorder exited at once"
        exit 1
    fi
}

case "${1:-region}" in
    region)
        # A second press while the region picker is open cancels it.
        if pkill -x slurp; then exit 0; fi
        GEOMETRY=$(slurp -f '%wx%h+%x+%y' 2>/dev/null) || exit 0
        start region -w region -region "$GEOMETRY"
        ;;
    screen)
        start screen -w screen -q ultra
        ;;
    *)
        echo "Usage: screen-record.sh {region|screen}" >&2
        exit 1
        ;;
esac
