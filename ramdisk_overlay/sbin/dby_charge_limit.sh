#!/system/bin/sh
# Optional, default-OFF recovery charge limit daemon for Huawei MatePad 11 (DBY-W09).
# Hardware-verified on recovery kernel 4.19.157-perf+: writing 0 to charging_enabled sets
# status="Not charging" (~0 mA) and writing 1 resumes charging immediately.
#
# Usage: put an integer between 50 and 99 (e.g. "80" or "LIMIT=80") in
#   /sdcard/Fox/charge_limit.conf   (or /external_sd/Fox/charge_limit.conf)
# Remove the file or write 0 to disable. When absent/invalid, charging stays enabled.

BAT=/sys/class/power_supply/battery
CAP_FILE="$BAT/capacity"
CHG_FILE="$BAT/charging_enabled"
LOG=/tmp/charge_limit.log
HYSTERESIS=5

[ -f "$CAP_FILE" ] && [ -w "$CHG_FILE" ] || exit 0

# Never restrict charging in FastbootD
if grep -q "twrpfastboot=1" /proc/cmdline 2>/dev/null; then
    exit 0
fi

read_limit() {
    for cfg in /sdcard/Fox/charge_limit.conf /external_sd/Fox/charge_limit.conf; do
        [ -f "$cfg" ] || continue
        val="$(grep -v '^[[:space:]]*#' "$cfg" 2>/dev/null | head -n 1 | tr -d ' \t\r')"
        case "$val" in
            LIMIT=*) val="${val#LIMIT=}" ;;
        esac
        case "$val" in
            ''|*[!0-9]*) continue ;;
        esac
        if [ "$val" -ge 50 ] && [ "$val" -le 99 ]; then
            echo "$val"
            return 0
        fi
    done
    echo 0
    return 0
}

set_chg() {
    want="$1"
    cur="$(cat "$CHG_FILE" 2>/dev/null)"
    if [ "$cur" != "$want" ]; then
        echo "$want" > "$CHG_FILE" 2>/dev/null
        echo "$(date '+%H:%M:%S') cap=$2 limit=$3 charging_enabled=$cur->$want" >> "$LOG"
    fi
}

echo "=== dby_charge_limit started (default OFF, valid range 50-99) ===" > "$LOG"
paused=0

while true; do
    limit="$(read_limit)"
    cap="$(cat "$CAP_FILE" 2>/dev/null)"
    case "$cap" in
        ''|*[!0-9]*) sleep 30; continue ;;
    esac

    if [ "$limit" -eq 0 ]; then
        if [ "$paused" -eq 1 ]; then
            set_chg 1 "$cap" "off"
            paused=0
        fi
    else
        resume=$((limit - HYSTERESIS))
        if [ "$cap" -ge "$limit" ]; then
            set_chg 0 "$cap" "$limit"
            paused=1
        elif [ "$cap" -le "$resume" ] || [ "$paused" -eq 0 ]; then
            set_chg 1 "$cap" "$limit"
            paused=0
        fi
    fi

    sleep 30
done
