#!/usr/bin/env bash
# =============================================================================
# sysinfo.sh — system info for QuickShell (SystemMonitors.qml), key=value lines
#
#   sysinfo.sh static              once at startup: kernel, boot time,
#                                  CPU / GPU model, backlight=0|1
#   sysinfo.sh poll [dev] [gpu]    CPU usage + temp, memory, disk, uptime;
#                                  rx/tx byte counters of network device `dev`
#                                  (QML turns two polls into a speed);
#                                  with "gpu": GPU temp, usage and VRAM
#
#   sysinfo.sh apps                the 4 busiest programs, one per line:
#                                  name <tab> CPU % of the machine <tab> MiB.
#                                  Takes 0.5 s: CPU is measured, not since start
#   sysinfo.sh health              failed=<unit> per failed service, reboot=0|1
#                                  (the running kernel's modules were replaced)
#
# "gpu" is passed only while the PC page is open: nvidia-smi is the one costly
# call (100-200 ms). A runtime-suspended NVIDIA GPU (Hybrid laptop) is not
# touched: gpu_asleep=1 instead, since hwmon / nvidia-smi would wake it.
#
# CPU temp comes from cpu-temp.sh (k10temp -> coretemp -> thermal_zone0).
# =============================================================================

HERE="$(dirname "${BASH_SOURCE[0]}")"

if [[ "${1:-}" == static ]]; then
    echo "kernel=$(uname -r)"
    echo "boot_speed=$(systemd-analyze 2>/dev/null | sed -n '1s/.*= //p')"
    echo "cpu_model=$(sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo | head -n1 \
        | sed 's/(R)//g; s/(TM)//g; s/  */ /g')"
    echo "gpu_model=$(sed -n 's/^Model:[[:space:]]*//p' /proc/driver/nvidia/gpus/*/information 2>/dev/null \
        | head -n1 | sed 's/NVIDIA GeForce //')"
    "$HERE/brightness.sh" has && echo "backlight=1" || echo "backlight=0"
    exit 0
fi

if [[ "${1:-}" == apps ]]; then
    # Second round only: the first shows averages since each process started.
    # Clean environment: a personal toprc would change the columns.
    env -i PATH="$PATH" HOME=/nonexistent LC_ALL=C top -b -n 2 -d 0.5 -w 512 \
        | awk -v cores="$(nproc)" -v ram="$(awk '/^MemTotal/ { print $2 / 1024 }' /proc/meminfo)" '
            /^ *PID/ { round++; next }
            round == 2 && $1 ~ /^[0-9]+$/ && $12 != "top" {
                name = $12; for (i = 13; i <= NF; i++) name = name " " $i
                cpu[name] += $9; mem[name] += $10
            }
            END { for (n in cpu) printf "%s\t%.0f\t%.0f\t%.2f\n", n, cpu[n] / cores, mem[n] * ram / 100, cpu[n] }' \
        | sort -t "$(printf '\t')" -k4,4gr -k3,3gr | head -n 4 | cut -f1-3
    exit 0
fi

if [[ "${1:-}" == health ]]; then
    for scope in --system --user; do
        systemctl "$scope" list-units --failed --plain --no-legend 2>/dev/null | awk '{ print "failed=" $1 }'
    done
    [[ -d "/usr/lib/modules/$(uname -r)" ]] && echo "reboot=0" || echo "reboot=1"
    exit 0
fi

[[ "${1:-}" == poll ]] || { echo "usage: sysinfo.sh static | apps | health | poll [net_device] [gpu]" >&2; exit 2; }
NET_DEV="${2:-}"
WANT_GPU="${3:-}"

PREV_STAT="${XDG_RUNTIME_DIR:-/tmp}/sysinfo-cpu-prev"

# --- CPU usage (state-file delta — no sleep) ---
read -r _ u n s i w q st _ < /proc/stat
busy=$((u + n + s + w + q + st))
total=$((busy + i))

if [[ -f "$PREV_STAT" ]]; then
    read -r pb pt < "$PREV_STAT"
    dt=$((total - pt))
    if (( dt > 0 )); then
        echo "cpu_usage=$(( (busy - pb) * 100 / dt ))"
    else
        echo "cpu_usage=0"
    fi
else
    echo "cpu_usage=0"
fi
echo "$busy $total" > "$PREV_STAT"

# --- CPU temp (single source of truth: cpu-temp.sh) ---
cpu_temp="$("$HERE/cpu-temp.sh" 2>/dev/null)"
[[ -n "$cpu_temp" ]] && echo "cpu_temp=$cpu_temp"

# --- GPU (only when asked) ---
if [[ "$WANT_GPU" == "gpu" ]]; then
    # NVIDIA display controller's runtime-PM state (bash reads, no spawns).
    _nv_status=""
    for _pci in /sys/bus/pci/devices/*; do
        read -r _v < "$_pci/vendor" 2>/dev/null || continue
        [[ "$_v" == "0x10de" ]] || continue
        read -r _c < "$_pci/class" 2>/dev/null || continue
        [[ "$_c" == 0x03* ]] || continue
        read -r _nv_status < "$_pci/power/runtime_status" 2>/dev/null
        break
    done
    if [[ "$_nv_status" == "suspended" ]]; then
        echo "gpu_asleep=1"
    elif command -v nvidia-smi &>/dev/null; then
        echo "gpu_asleep=0"
        # Nvidia path (desktop 3080 Ti, laptop 4070).
        # Temp from hwmon (instant), util+VRAM from nvidia-smi (no sysfs equiv).
        for _hwmon in /sys/class/hwmon/hwmon*/; do
            if [[ -f "${_hwmon}name" && "$(cat "${_hwmon}name")" == "nvidia" && -f "${_hwmon}temp1_input" ]]; then
                echo "gpu_temp=$(( $(cat "${_hwmon}temp1_input") / 1000 ))"
                break
            fi
        done
        GPU_LINE=$(nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null)
        if [[ -n "$GPU_LINE" ]]; then
            IFS=', ' read -r gu gmu gmt <<< "$GPU_LINE"
            echo "gpu_usage=${gu// /}"
            echo "gpu_mem_used=${gmu// /}"
            echo "gpu_mem_total=${gmt// /}"
        fi
    else
        # AMD path (future AMD-only machine, or iGPU-only fallback). sysfs, instant.
        for _hwmon in /sys/class/hwmon/hwmon*/; do
            [[ -f "${_hwmon}name" && "$(cat "${_hwmon}name" 2>/dev/null)" == "amdgpu" ]] || continue
            [[ -f "${_hwmon}temp1_input" ]] && echo "gpu_temp=$(( $(cat "${_hwmon}temp1_input") / 1000 ))"
            _dev="$(readlink -f "${_hwmon}device" 2>/dev/null)"
            if [[ -n "$_dev" ]]; then
                [[ -f "$_dev/gpu_busy_percent" ]]   && echo "gpu_usage=$(cat "$_dev/gpu_busy_percent")"
                [[ -f "$_dev/mem_info_vram_used" ]]  && echo "gpu_mem_used=$(( $(cat "$_dev/mem_info_vram_used") / 1048576 ))"
                [[ -f "$_dev/mem_info_vram_total" ]] && echo "gpu_mem_total=$(( $(cat "$_dev/mem_info_vram_total") / 1048576 ))"
            fi
            break
        done
    fi
fi

# --- RAM (MiB) ---
free -m | awk '
    /^Mem:/  { printf "ram_used=%d\nram_total=%d\n",  $3, $2 }
'

# --- Disk (root partition, GiB) ---
df -BG / | awk 'NR==2 { gsub("G",""); printf "disk_used=%d\ndisk_total=%d\n", $3, $2 }'

# --- Network counters (only if a device was passed) ---
if [[ -n "$NET_DEV" ]]; then
    RX_FILE="/sys/class/net/$NET_DEV/statistics/rx_bytes"
    TX_FILE="/sys/class/net/$NET_DEV/statistics/tx_bytes"
    [[ -f "$RX_FILE" ]] && echo "net_rx_bytes=$(cat "$RX_FILE")"
    [[ -f "$TX_FILE" ]] && echo "net_tx_bytes=$(cat "$TX_FILE")"
fi

# --- Uptime (calculated from /proc/uptime — no process spawn) ---
read -r up _ < /proc/uptime
up=${up%.*}
days=$((up / 86400))
hours=$(( (up % 86400) / 3600 ))
mins=$(( (up % 3600) / 60 ))
printf "uptime="
(( days > 0 )) && printf "%d days, " "$days"
(( hours > 0 )) && printf "%d hours, " "$hours"
printf "%d minutes\n" "$mins"
