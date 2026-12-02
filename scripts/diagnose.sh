#!/bin/bash
# Read-only battery drain diagnosis for macOS.
# Changes nothing. Needs no password. Takes about 40 seconds. Run with bash, not zsh.
#
# Usage: bash diagnose.sh [sample_seconds]

SAMPLE="${1:-30}"

section() { printf '\n===== %s =====\n' "$1"; }

section "SYSTEM"
sw_vers 2>/dev/null
uptime

section "BATTERY"
pmset -g batt | tail -n +2
# Live draw in milliwatts. InstantAmperage is a signed 64-bit value printed
# unsigned; bash arithmetic wraps it back (zsh does not, so run with bash).
# It is smoothed by the battery controller, so repeated reads seconds apart
# often match. Compare readings minutes apart, not single samples.
read_mw() {
  local b a v
  b="$(ioreg -rn AppleSmartBattery 2>/dev/null)"
  a="$(printf '%s\n' "$b" | grep -oE '"InstantAmperage" ?= ?[0-9]+' | head -1 | grep -oE '[0-9]+$')"
  v="$(printf '%s\n' "$b" | grep -oE '"Voltage" ?= ?[0-9]+' | head -1 | grep -oE '[0-9]+$')"
  [ -n "$a" ] && [ -n "$v" ] && echo $(( (a + 0) * v / 1000 ))
}
fmt_w() { local m=$1; [ "$m" -lt 0 ] && m=$(( -m )); echo "$(( m / 1000 )).$(( m % 1000 / 100 ))"; }

BAT="$(ioreg -rn AppleSmartBattery 2>/dev/null)"
key() { printf '%s\n' "$BAT" | grep -oE "\"$1\" ?= ?[0-9]+" | head -1 | grep -oE '[0-9]+$'; }
CYCLES="$(key CycleCount)"
FULL="$(key AppleRawMaxCapacity)"
DESIGN="$(key DesignCapacity)"
VOLTS="$(key Voltage)"
[ -n "$CYCLES" ] && echo "cycle count: $CYCLES"
if [ -n "$FULL" ] && [ -n "$DESIGN" ] && [ "$DESIGN" -gt 0 ]; then
  echo "health: $FULL of $DESIGN mAh design ($(( 100 * FULL / DESIGN ))%)"
fi
MW1="$(read_mw)"
[ -n "$MW1" ] && echo "draw at start: $(fmt_w "$MW1") W ($([ "$MW1" -lt 0 ] && echo discharging || echo charging))"

section "POWER SETTINGS"
pmset -g | grep -iE "lowpowermode|powermode|displaysleep|^ sleep|powernap"

section "TOP CPU OVER ${SAMPLE}s"
top -l 2 -s "$SAMPLE" -o cpu -n 20 -stats pid,command,cpu,power,time | awk '/^PID/{n++} n==2'

section "DRAW"
MW2="$(read_mw)"
if [ -n "$MW1" ] && [ -n "$MW2" ]; then
  AVG=$(( (MW1 + MW2) / 2 ))
  echo "draw at start: $(fmt_w "$MW1") W, after ${SAMPLE}s: $(fmt_w "$MW2") W, average: $(fmt_w "$AVG") W"
  if [ "$AVG" -lt 0 ] && [ -n "$FULL" ] && [ -n "$VOLTS" ]; then
    WH_X10=$(( FULL * VOLTS / 100000 ))
    echo "battery holds about $(( WH_X10 / 10 )).$(( WH_X10 % 10 )) Wh"
    echo "full charge at this draw: about $(( WH_X10 * 1000 / (-AVG) / 10 )).$(( WH_X10 * 1000 / (-AVG) % 10 )) hours"
  fi
fi

section "SLEEP BLOCKERS"
pmset -g assertions | grep -E "^\s+pid [0-9]+" | grep -iE "PreventUserIdleSystemSleep|PreventSystemSleep|PreventUserIdleDisplaySleep|BackgroundTask" | sed -E 's/\[0x[0-9a-f]+\] //'

section "KNOWN POST-UPDATE CULPRITS (cpu% / total cpu time)"
for p in mobileassetd mds mds_stores corespotlightd mdworker_shared photoanalysisd mediaanalysisd siriactionsd siriknowledged generativeexperiencesd intelligenceplatformd softwareupdated cloudd bird fileproviderd photolibraryd kernel_task WindowServer; do
  ps -axo pid=,%cpu=,time=,comm= | awk -v p="$p" '{n=$4; sub(".*/","",n)} n==p {printf "%-24s pid %-6s cpu %5s%%  time %s\n", p, $1, $2, $3}'
done

section "SPOTLIGHT"
mdutil -s / 2>/dev/null

section "SIRI"
printf 'Assistant Enabled: '; defaults read com.apple.assistant.support "Assistant Enabled" 2>/dev/null || echo "unknown"

section "BROWSER AND CHAT APP PROCESS COUNTS"
ps -axo comm= | grep '\.app/' | sed -E 's#^.*/([^/]+)\.app/.*$#\1#' | sort | uniq -c | sort -rn | head -15

section "DISPLAYS"
ioreg -rc AppleARMBacklight 2>/dev/null | grep -oE '"brightness"=\{[^}]*\}' | head -1 | \
  awk -F'[=,}]' '{for(i=1;i<=NF;i++){if($i~/"max"/)m=$(i+1); if($i~/"value"/)v=$(i+1)}} END{if(m>0) printf "built-in brightness: %d%%\n", 100*v/m}'

system_profiler SPDisplaysDataType 2>/dev/null | grep -E "^\s{8}[A-Za-z].*:$|Resolution|Connection Type"

echo
echo "Done. Nothing was changed."
