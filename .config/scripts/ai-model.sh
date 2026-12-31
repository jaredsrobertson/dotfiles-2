#!/usr/bin/env bash
# =============================================================================
# ai-model.sh: computer-agent's model ([llm].model in its local.toml)
#
#   ai-model.sh              "<name> loaded|idle" for fastfetch; no output (= no
#                            line) if none is set. Runs in every new shell: keep
#                            it fast
#   ai-model.sh get          for the bar's picker: current=<name>, and one
#                            option=<name> per text model llama-swap offers
#   ai-model.sh set <name>   switch; a running voice agent restarts to use it
# =============================================================================
set -uo pipefail

CONF="$HOME/.config/computer-agent/local.toml"
SERVER=http://127.0.0.1:9292
[[ -r "$CONF" ]] || exit 0

# model = "..." in the [llm] table
current() {
    local table="" line re='^[[:space:]]*model[[:space:]]*=[[:space:]]*["'\'']([^"'\'']+)'
    name=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^[[:space:]]*\[([^]]+)\] ]]; then table="${BASH_REMATCH[1]}"
        elif [[ "$table" == llm && "$line" =~ $re ]]; then name="${BASH_REMATCH[1]}"; fi
    done < "$CONF"
}

# A model that states its output and does not write text (image generation) is
# no use to the agent.
options() {
    curl -fs -m 2 "$SERVER/v1/models" | jq -r '[.data[]
        | select((.architecture.output_modalities // ["text"]) | index("text")) | .id] | sort[]'
}

# Only the name changes: comments and the other settings stay as they are.
write() {
    local file tmp
    file=$(readlink -f "$CONF")
    tmp=$(mktemp "$file.XXXXXX") || return 1
    if awk -v name="$1" '
        function add() { print "model = \"" name "\""; done = 1 }
        /^[ \t]*\[/ {
            if (llm && !done) add()             # table without a model
            llm = ($0 ~ /^[ \t]*\[llm\]/)
        }
        llm && !done && /^[ \t]*model[ \t]*=/ {
            rest = $0
            sub(/^[ \t]*model[ \t]*=[ \t]*("[^"]*"|\047[^\047]*\047)?/, "", rest)
            print "model = \"" name "\"" rest
            done = 1
            next
        }
        { print }
        END { if (!done) { if (!llm) print "\n[llm]"; add() } }
    ' "$file" > "$tmp" && chmod --reference="$file" "$tmp" && mv "$tmp" "$file"; then return 0; fi
    rm -f "$tmp"
    return 1
}

case "${1:-}" in
    "")
        current
        [[ -n "$name" ]] || exit 0
        # A server that does not answer must not hold up the prompt
        state=idle
        running=$(curl -fs -m 0.1 "$SERVER/running" 2>/dev/null)
        [[ "$running" == *"\"$name\""* ]] && state=loaded
        printf '%s \e[2m%s\e[22m\n' "$name" "$state"
        ;;
    get)
        current
        echo "current=$name"
        options | sed 's/^/option=/'
        ;;
    set)
        if [[ -z "${2:-}" ]] || ! grep -qxF -- "$2" <<< "$(options)" || ! write "$2"; then
            notify-send -u critical -a "AI" "Model not changed" "Could not switch to '${2:-}'"
            exit 1
        fi
        systemctl --user try-restart agent-voice.service 2>/dev/null
        ;;
    *) echo "usage: ai-model.sh [get | set <name>]" >&2; exit 2 ;;
esac
