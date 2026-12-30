#!/usr/bin/env bash
# =============================================================================
# sysinfo.sh — system info for QuickShell (SystemMonitors.qml), key=value lines
#
#   sysinfo.sh static              once at startup: short CPU / GPU
#                                  names, backlight=0|1, and the sysfs
#                                  paths QML reads by itself: cpu_temp_file,
#                                  backlight_dir (empty: none)
#   sysinfo.sh cpu | gpu           only that name (fastfetch, in every new shell)
#   sysinfo.sh poll                CPU usage, memory, disk, uptime, GPU temp,
#                                  usage and VRAM
#   sysinfo.sh health              failed=<unit> per failed service, reboot=0|1
#                                  (the running kernel's modules were replaced),
#                                  boot_speed: from power-on until systemd is
#                                  done, boot menu included = the total of
#                                  systemd-analyze (missing while the boot still
#                                  runs)
#
# `poll` and `health` run only while the system page is open: nvidia-smi alone takes
# 100-200 ms. A runtime-suspended NVIDIA GPU (Hybrid laptop) is not touched:
# gpu_suspended=1 instead, since hwmon / nvidia-smi would wake it.
# =============================================================================

HERE="$(dirname "${BASH_SOURCE[0]}")"

# The file with the CPU temperature, in thousandths of a degree:
# k10temp Tccd1 (else Tctl) -> coretemp Package -> thermal_zone0
cpu_temp_file() {
    local dir name label file=""
    for dir in /sys/class/hwmon/hwmon*; do
        read -r name 2>/dev/null < "$dir/name" || continue
        [[ "$name" == k10temp || "$name" == coretemp ]] || continue
        file="$dir/temp1_input"
        if [[ "$name" == k10temp ]]; then
            label="$(grep -lx Tccd1 "$dir"/temp*_label 2>/dev/null | head -n1)"
            [[ -n "$label" ]] && file="${label%_label}_input"
        fi
        break
    done
    [[ -r "$file" ]] || file=/sys/class/thermal/thermal_zone0/temp
    [[ -r "$file" ]] && echo "$file"
}

# "Intel i7-13700HX", "AMD Ryzen 7 9800X3D"
cpu_name() {
    sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo | head -n1 \
        | sed -E 's/\((R|TM)\)//g; s/  +/ /g; s/^[0-9]+th Gen //; s/^Intel Core /Intel /; s/ [0-9]+-Core Processor.*//'
}

# "RTX 4070 8GB". Only nvidia-smi knows the memory size, and it wakes a suspended
# GPU: asked once per GPU, then kept.
gpu_name() {
    local cache="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/gpu-memory" name known="" mib=""
    name="$(sed -n 's/^Model:[[:space:]]*//p' /proc/driver/nvidia/gpus/*/information 2>/dev/null \
        | head -n1 | sed 's/^NVIDIA //; s/^GeForce //; s/ Laptop GPU$//')"
    [[ -n "$name" ]] || return 0
    [[ -r "$cache" ]] && IFS=$'\t' read -r known mib < "$cache"
    if [[ "$known" != "$name" || ! "$mib" =~ ^[0-9]+$ ]]; then
        mib="$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1)"
        [[ "$mib" =~ ^[0-9]+$ ]] || { echo "$name"; return 0; }
        mkdir -p "${cache%/*}" && printf '%s\t%s\n' "$name" "$mib" > "$cache"
    fi
    echo "$name $(( (mib + 512) / 1024 ))GB"
}

case "${1:-}" in
    cpu) cpu_name; exit 0 ;;
    gpu) gpu_name; exit 0 ;;
esac

if [[ "${1:-}" == static ]]; then
    echo "cpu_model=$(cpu_name)"
    echo "gpu_model=$(gpu_name)"
    "$HERE/brightness.sh" has && echo "backlight=1" || echo "backlight=0"
    echo "backlight_dir=$("$HERE/brightness.sh" device)"
    echo "cpu_temp_file=$(cpu_temp_file)"
    exit 0
fi

if [[ "${1:-}" == health ]]; then
    for scope in --system --user; do
        systemctl "$scope" list-units --failed --plain --no-legend 2>/dev/null | awk '{ print "failed=" $1 }'
    done
    [[ -d "/usr/lib/modules/$(uname -r)" ]] && echo "reboot=0" || echo "reboot=1"
    # Microseconds: Finish counts from the start of the kernel, Firmware is the
    # time before it, boot loader included (0 = the firmware does not report it)
    systemctl show -p FirmwareTimestampMonotonic -p FinishTimestampMonotonic 2>/dev/null \
        | awk -F= '{ t[$1] = $2 }
            END {
                done = t["FinishTimestampMonotonic"]
                if (done > 0) printf "boot_speed=%.1f s\n", (t["FirmwareTimestampMonotonic"] + done) / 1000000
            }'
    exit 0
fi

[[ "${1:-}" == poll ]] || { echo "usage: sysinfo.sh static | cpu | gpu | health | poll" >&2; exit 2; }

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

# --- GPU ---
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
    echo "gpu_suspended=1"
elif command -v nvidia-smi &>/dev/null; then
    echo "gpu_suspended=0"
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

# --- RAM (MiB) ---
free -m | awk '
    /^Mem:/  { printf "ram_used=%d\nram_total=%d\n",  $3, $2 }
'

# --- Disk (root partition, GiB) ---
df -BG / | awk 'NR==2 { gsub("G",""); printf "disk_used=%d\ndisk_total=%d\n", $3, $2 }'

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
