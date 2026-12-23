#!/usr/bin/env bash
# =============================================================================
# screen-record.sh — Toggle screen recording with gpu-screen-recorder
#
# Usage:
#   screen-record.sh region   # Select area to record (or stop if active)
#   screen-record.sh screen   # Record full screen (or stop if active)
# =============================================================================

RECORDING_DIR="$HOME/Videos/Recordings"
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/gpu-screen-recorder.pid"

mkdir -p "$RECORDING_DIR"

stop_recording() {
    if [[ -f "$PIDFILE" ]]; then
        local pid
        pid=$(cat "$PIDFILE")
        if kill -0 "$pid" 2>/dev/null; then
            kill -INT "$pid"
            # Wait for the process to finish writing
            for _ in {1..20}; do
                kill -0 "$pid" 2>/dev/null || break
                sleep 0.1
            done
            # Escalate if still alive
            if kill -0 "$pid" 2>/dev/null; then
                kill -TERM "$pid" 2>/dev/null
                sleep 1
                kill -0 "$pid" 2>/dev/null && kill -KILL "$pid" 2>/dev/null
            fi
            rm -f "$PIDFILE"
            notify-send --app-name="Recording" -t 3000 \
                "󰻃 Recording saved" "$RECORDING_DIR"
            return 0
        fi
        rm -f "$PIDFILE"
    fi
    return 1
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
    echo "$pid" > "$PIDFILE"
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
