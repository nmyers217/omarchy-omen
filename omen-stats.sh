#!/usr/bin/env bash
set -u

profile=$(powerprofilesctl get 2>/dev/null || echo "balanced")
ec_profile=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null || echo "")

hwmon_dir=""
for d in /sys/devices/platform/hp-wmi/hwmon/hwmon*; do
  if [ -d "$d" ]; then
    hwmon_dir="$d"
    break
  fi
done

has_fans="0"
fan1="0"
fan2="0"
fan_mode="2"
if [ -n "$hwmon_dir" ]; then
  if [ -r "$hwmon_dir/fan1_input" ] || [ -r "$hwmon_dir/fan2_input" ]; then
    has_fans="1"
    [ -r "$hwmon_dir/fan1_input" ] && fan1=$(cat "$hwmon_dir/fan1_input" 2>/dev/null || echo "0")
    [ -r "$hwmon_dir/fan2_input" ] && fan2=$(cat "$hwmon_dir/fan2_input" 2>/dev/null || echo "0")
  fi
  [ -r "$hwmon_dir/pwm1_enable" ] && fan_mode=$(cat "$hwmon_dir/pwm1_enable" 2>/dev/null || echo "2")
fi

powerd=$(systemctl is-active nvidia-powerd 2>/dev/null || echo "inactive")
shader_cache=$(du -sh "$HOME/.cache/nvidia" 2>/dev/null | awk '{print $1}')
[ -z "$shader_cache" ] && shader_cache="0"

cpu_temp=""
for d in /sys/class/hwmon/hwmon*; do
  [ -r "$d/name" ] || continue
  hname=$(cat "$d/name" 2>/dev/null || echo "")
  if [ "$hname" = "k10temp" ] || [ "$hname" = "coretemp" ]; then
    if [ -r "$d/temp1_input" ]; then
      raw_cpu=$(cat "$d/temp1_input" 2>/dev/null || echo "")
      if [ -n "$raw_cpu" ]; then
        cpu_temp=$(( (raw_cpu + 500) / 1000 ))
        break
      fi
    fi
  fi
done

has_nvidia="0"
gpu_name=""
gpu_power="0"
gpu_clock="0"
gpu_util="0"
gpu_temp="0"
gpu_vram_used="0"
gpu_vram_total="0"
gpu_limit="80"
gpu_max_limit="115"

if command -v nvidia-smi >/dev/null 2>&1; then
  nv_line=$(nvidia-smi --query-gpu=name,power.draw,clocks.gr,utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n 1)
  if [ -n "$nv_line" ]; then
    has_nvidia="1"
    IFS=',' read -r gpu_name gpu_power gpu_clock gpu_util gpu_temp gpu_vram_used gpu_vram_total <<< "$nv_line"
    gpu_name=$(echo "$gpu_name" | xargs | sed 's/^NVIDIA GeForce //; s/ Laptop GPU$//')
    gpu_power=$(echo "$gpu_power" | xargs)
    gpu_clock=$(echo "$gpu_clock" | xargs)
    gpu_util=$(echo "$gpu_util" | xargs)
    gpu_temp=$(echo "$gpu_temp" | xargs)
    gpu_vram_used=$(echo "$gpu_vram_used" | xargs)
    gpu_vram_total=$(echo "$gpu_vram_total" | xargs)
  fi
  nv_power=$(nvidia-smi -q -d POWER 2>/dev/null)
  cur_lim=$(echo "$nv_power" | awk -F':' '/Current Power Limit/ && $2 !~ /N\/A/ {gsub(/[^0-9.]/, "", $2); print $2; exit}')
  max_lim=$(echo "$nv_power" | awk -F':' '/Max Power Limit/ && $2 !~ /N\/A/ {gsub(/[^0-9.]/, "", $2); print $2; exit}')
  [ -n "$cur_lim" ] && gpu_limit="$cur_lim"
  [ -n "$max_lim" ] && gpu_max_limit="$max_lim"
fi

printf 'profile=%s\n' "$profile"
printf 'ec_profile=%s\n' "$ec_profile"
printf 'has_fans=%s\n' "$has_fans"
printf 'fan1=%s\n' "$fan1"
printf 'fan2=%s\n' "$fan2"
printf 'fan_mode=%s\n' "$fan_mode"
printf 'powerd=%s\n' "$powerd"
printf 'shader_cache=%s\n' "$shader_cache"
printf 'cpu_temp=%s\n' "$cpu_temp"
printf 'has_nvidia=%s\n' "$has_nvidia"
printf 'gpu_name=%s\n' "$gpu_name"
printf 'gpu_power=%s\n' "$gpu_power"
printf 'gpu_limit=%s\n' "$gpu_limit"
printf 'gpu_max_limit=%s\n' "$gpu_max_limit"
printf 'gpu_clock=%s\n' "$gpu_clock"
printf 'gpu_util=%s\n' "$gpu_util"
printf 'gpu_temp=%s\n' "$gpu_temp"
printf 'gpu_vram_used=%s\n' "$gpu_vram_used"
printf 'gpu_vram_total=%s\n' "$gpu_vram_total"
