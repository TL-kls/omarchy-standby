#!/bin/bash
set -u

# Instantaneous /proc/stat CPU counters (delta computed in QML so this script never sleeps)
read -r _ u n s i io irq sirq st _ < /proc/stat
cpu_total=$((u + n + s + i + io + irq + sirq + st))
cpu_idle=$((i + io))

# Memory from /proc/meminfo
read -r mem_total_kb mem_avail_kb < <(
  awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%d %d\n", t+0, a+0}' /proc/meminfo
)
mem_used_kb=$((mem_total_kb - mem_avail_kb))
mem_pct=0
(( mem_total_kb > 0 )) && mem_pct=$(( (mem_used_kb * 100) / mem_total_kb ))
mem_used_gb=$(awk -v k="$mem_used_kb" 'BEGIN{printf "%.1f", k/1048576}')
mem_total_gb=$(awk -v k="$mem_total_kb" 'BEGIN{printf "%.1f", k/1048576}')

# Root disk space
read -r disk_free disk_pct < <(df -BG / 2>/dev/null | awk 'NR==2{gsub(/G/,"",$4); gsub(/%/,"",$5); print $4, $5}')
: "${disk_free:=0}" "${disk_pct:=0}"

# CPU package thermal sensor
temp_c=0
for z in /sys/class/thermal/thermal_zone*; do
  [[ -r "$z/type" && -r "$z/temp" ]] || continue
  t=$(<"$z/type")
  if [[ "$t" == *pkg* || "$t" == *core* || "$t" == *cpu* || "$t" == *Tctl* ]]; then
    raw=$(<"$z/temp")
    temp_c=$((raw / 1000))
    break
  fi
done
if (( temp_c == 0 )) && [[ -r /sys/class/thermal/thermal_zone0/temp ]]; then
  raw=$(</sys/class/thermal/thermal_zone0/temp)
  temp_c=$((raw / 1000))
fi

# Battery
bat_pct=-1
bat_status="AC"
for b in /sys/class/power_supply/BAT*; do
  if [[ -r "$b/capacity" ]]; then
    bat_pct=$(<"$b/capacity")
    [[ -r "$b/status" ]] && bat_status=$(<"$b/status")
    break
  fi
done

# Uptime & load average
read -r up_sec _ < /proc/uptime
up_int=${up_sec%.*}
up_days=$((up_int / 86400))
up_hours=$(( (up_int % 86400) / 3600 ))
up_mins=$(( (up_int % 3600) / 60 ))
if (( up_days > 0 )); then
  uptime_str="${up_days}d ${up_hours}h ${up_mins}m"
else
  uptime_str="${up_hours}h ${up_mins}m"
fi
read -r load1 load5 _ < /proc/loadavg

# Privacy-safe network status (no IP address exposed)
net_state="OFFLINE"
net_type="Disconnected"
for npath in /sys/class/net/*; do
  iface=${npath##*/}
  [[ "$iface" == "lo" || "$iface" == docker* || "$iface" == br-* || "$iface" == veth* || "$iface" == tailscale* ]] && continue
  if [[ -r "$npath/operstate" && "$(<"$npath/operstate")" == "up" ]]; then
    net_state="ONLINE"
    if [[ -d "$npath/wireless" ]]; then
      net_type="Wi-Fi"
    else
      net_type="Ethernet"
    fi
    break
  fi
done

# Live AI usage from Omarchy's usage cache (if present)
usage_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/agents/usage"
ai_read_pair() {
  local file="$usage_dir/$1.json"
  [[ -r "$file" ]] || { echo "-1 -1"; return; }
  jq -r '
    (.limits // []) as $l |
    if ($l | length) >= 2 then
      "\(($l[0].percent * 100) | round) \(($l[1].percent * 100) | round)"
    elif ($l | length) == 1 then
      "\(($l[0].percent * 100) | round) -1"
    else "-1 -1" end
  ' "$file" 2>/dev/null || echo "-1 -1"
}
read -r agy_5h agy_wk < <(ai_read_pair agy)
read -r codex_5h codex_wk < <(ai_read_pair codex)

omarchy_ver=$(omarchy-version 2>/dev/null | head -n 1 || true)
if [[ -n "$omarchy_ver" ]]; then
  os_ver="Omarchy $omarchy_ver"
else
  os_ver=$(awk -F= '/^PRETTY_NAME=/{gsub(/"/,"",$2); print $2; exit}' /etc/os-release 2>/dev/null || echo "Linux")
fi
kernel_ver=$(uname -r 2>/dev/null || echo "—")

jq -nc \
  --argjson cpuTotal "$cpu_total" \
  --argjson cpuIdle "$cpu_idle" \
  --argjson memPct "$mem_pct" \
  --arg memUsedGb "$mem_used_gb" \
  --arg memTotalGb "$mem_total_gb" \
  --arg diskFree "$disk_free" \
  --argjson diskPct "$disk_pct" \
  --argjson tempC "$temp_c" \
  --argjson batPct "$bat_pct" \
  --arg batStatus "$bat_status" \
  --arg uptime "$uptime_str" \
  --arg load1 "$load1" \
  --arg load5 "$load5" \
  --arg netState "$net_state" \
  --arg netType "$net_type" \
  --argjson agy5h "$agy_5h" \
  --argjson agyWk "$agy_wk" \
  --argjson codex5h "$codex_5h" \
  --argjson codexWk "$codex_wk" \
  --arg osVer "$os_ver" \
  --arg kernelVer "$kernel_ver" \
  '{cpuTotal:$cpuTotal,cpuIdle:$cpuIdle,memPct:$memPct,memUsedGb:$memUsedGb,memTotalGb:$memTotalGb,diskFree:$diskFree,diskPct:$diskPct,tempC:$tempC,batPct:$batPct,batStatus:$batStatus,uptime:$uptime,load1:$load1,load5:$load5,netState:$netState,netType:$netType,agy5h:$agy5h,agyWk:$agyWk,codex5h:$codex5h,codexWk:$codexWk,osVer:$osVer,kernelVer:$kernelVer}'
