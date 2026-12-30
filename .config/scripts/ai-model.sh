#!/usr/bin/env bash
# =============================================================================
# ai-model.sh: computer-agent's model, loaded or idle, for fastfetch. No output
# (= no line) if none is set. Runs in every new shell: keep it fast.
# =============================================================================
set -uo pipefail

CONF="$HOME/.config/computer-agent/local.toml"
[[ -r "$CONF" ]] || exit 0

# model = "..." in the [llm] table
table="" name=""
re='^[[:space:]]*model[[:space:]]*=[[:space:]]*["'\'']([^"'\'']+)'
while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*\[([^]]+)\] ]]; then table="${BASH_REMATCH[1]}"
    elif [[ "$table" == llm && "$line" =~ $re ]]; then name="${BASH_REMATCH[1]}"; fi
done < "$CONF"
[[ -n "$name" ]] || exit 0

# A server that does not answer must not hold up the prompt
state=idle
running=$(curl -fs -m 0.1 http://127.0.0.1:9292/running 2>/dev/null)
[[ "$running" == *"\"$name\""* ]] && state=loaded
printf '%s \e[2m%s\e[22m\n' "$name" "$state"
