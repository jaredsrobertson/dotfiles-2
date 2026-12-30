#!/usr/bin/env bash
# =============================================================================
# fastfetch-line.sh: lines fastfetch has no short form for
#
#   fastfetch-line.sh cpu      i7-13700HX
#   fastfetch-line.sh gpu      RTX 4070 Laptop (NVIDIA only; does not wake it)
#   fastfetch-line.sh model    computer-agent's model, loaded or idle
#
# No output = no line. Runs in every new shell: keep it fast.
# =============================================================================
set -uo pipefail

# First "<name> : <value>" of a /proc file
field() {
    local key value
    while IFS=: read -r key value; do
        if [[ "$key" == "$1"* ]]; then echo "${value#"${value%%[![:space:]]*}"}"; return; fi
    done < "$2"
}

cpu() {
    local name
    name=$(field "model name" /proc/cpuinfo)
    name=${name//(R)/} name=${name//(TM)/}
    name=${name#*th Gen } name=${name#Intel Core } name=${name#AMD }
    echo "${name% [0-9]*-Core Processor*}"
}

gpu() {
    local name info
    for info in /proc/driver/nvidia/gpus/*/information; do
        [[ -r "$info" ]] || return
        name=$(field Model "$info")
        name=${name#NVIDIA } name=${name#GeForce }
        echo "${name% GPU}"
        return
    done
}

model() {
    local conf="$HOME/.config/computer-agent/local.toml" line table="" name="" state=idle running
    local re='^[[:space:]]*model[[:space:]]*=[[:space:]]*["'\'']([^"'\'']+)'
    [[ -r "$conf" ]] || return
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^[[:space:]]*\[([^]]+)\] ]]; then table="${BASH_REMATCH[1]}"
        elif [[ "$table" == llm && "$line" =~ $re ]]; then name="${BASH_REMATCH[1]}"; fi
    done < "$conf"
    [[ -n "$name" ]] || return

    # A server that does not answer must not hold up the prompt
    running=$(curl -fs -m 0.1 http://127.0.0.1:9292/running 2>/dev/null)
    [[ "$running" == *"\"$name\""* ]] && state=loaded
    printf '%s \e[2m%s\e[22m\n' "$name" "$state"
}

case "${1:-}" in
    cpu|gpu|model) "$1" ;;
    *) echo "Usage: fastfetch-line.sh cpu|gpu|model" >&2; exit 1 ;;
esac
exit 0
