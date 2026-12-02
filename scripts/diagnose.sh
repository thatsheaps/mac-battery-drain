#!/bin/bash
# Read-only battery drain diagnosis for macOS.
# Changes nothing. Needs no password. Takes about 40 seconds.
#
# Usage: bash diagnose.sh [sample_seconds]

SAMPLE="${1:-30}"

section() { printf '\n===== %s =====\n' "$1"; }

section "SYSTEM"
sw_vers 2>/dev/null
uptime

section "BATTERY"
pmset -g batt | tail -n +2
BAT="$(ioreg -rn AppleSmartBattery 2>/dev/null)"
key() { printf '%s\n' "$BAT" | grep -oE "\"$1\" ?= ?[0-9]+" | head -1 | grep -oE '[0-9]+$'; }
CYCLES="$(key CycleCount)"
FULL="$(key AppleRawMaxCapacity)"
DESIGN="$(key DesignCapacity)"
AMPS="$(key InstantAmperage)"
VOLTS="$(key Voltage)"
[ -n "$CYCLES" ] && echo "cycle count: $CYCLES"
if [ -n "$FULL" ] && [ -n "$DESIGN" ] && [ "$DESIGN" -gt 0 ]; then
  echo "health: $FULL of $DESIGN mAh design ($(( 100 * FULL / DESIGN ))%)"
fi
if [ -n "$AMPS" ] && [ -n "$VOLTS" ]; then
  # InstantAmperage is a signed 64-bit value printed unsigned; bash arithmetic wraps it back.
  AMPS=$(( AMPS + 0 ))
  MW=$(( AMPS * VOLTS / 1000 ))
  echo "instant draw: $(( MW / 1000 )).$(( (MW < 0 ? -MW : MW) % 1000 / 100 )) W (negative = discharging)"
fi

section "POWER SETTINGS"
pmset -g | grep -iE "lowpowermode|powermode|displaysleep|^ sleep|powernap"

section "TOP CPU OVER ${SAMPLE}s"
top -l 2 -s "$SAMPLE" -o cpu -n 20 -stats pid,command,cpu,power,time | awk '/^PID/{n++} n==2'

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
system_profiler SPDisplaysDataType 2>/dev/null | grep -E "^\s{8}[A-Za-z].*:$|Resolution|Connection Type"

echo
echo "Done. Nothing was changed."
