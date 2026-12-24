#!/bin/zsh
# drive_quiet.sh <venue> <race seconds> [hands]: test race without a window, faster than real time. No pictures.
cd "${0:A:h}/.."; log=build/quiet_$1${3:+_$3}.log
timeout -k 5 150 tools/heavy.sh godot --headless --fixed-fps 60 --path . -- autotest venue=$1 tier=1 seconds=$2 hands=${3:-0} > $log 2>&1
echo "$1 exit $?"; grep -E "AUTOTEST t=|TIMED" $log; grep -E "ERROR|  at:" $log | sort | uniq -c | sort -rn | head -12
