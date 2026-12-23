#!/usr/bin/env bash
# voice-agent.sh — start computer-agent's voice loop, if it should run now
#
# Only on a machine that opted in (the agent's install.sh --enable-voice writes
# the marker file), not switched off in the bar ("off" in that file), and only
# while the session is unlocked. Called at session start (autostart.lua) and on
# every unlock (hypridle.conf, which also stops it on lock).
marker="${XDG_STATE_HOME:-$HOME/.local/state}/computer-agent/voice-autostart"
[[ -f "$marker" ]] && ! grep -qx off "$marker" || exit 0

# It opens every sound card directly as it starts, and a card that is busy while
# WirePlumber sets it up can stay silent for the whole session: wait until the
# speakers and the microphone have ports.
for _ in {1..40}; do
    pw-link -i | grep -q "^alsa_output" && pw-link -o | grep -q "^alsa_input" && break
    sleep 0.25
done

[[ "$(hyprctl locked 2>/dev/null)" == true* ]] && exit 0      # the unlock starts it
systemctl --user start agent-voice
