#!/bin/zsh
# drive_quiet.sh <venue> <race seconds> [hands] [more, e.g. roam=1 left=600]: test race without a window, faster than real time. No pictures.
cd "${0:A:h}/.."; log=build/quiet_$1${3:+_$3}${4:+_${(j:_:)@[4,-1]}}.log
timeout -k 5 150 tools/heavy.sh godot --headless --fixed-fps 60 --path . -- autotest venue=$1 tier=1 seconds=$2 hands=${3:-0} "${@[4,-1]}" > $log 2>&1
echo "$1 exit $?"; grep -E "AUTOTEST t=|AUTOTEST roam.*|TIMED" $log; grep -E "ERROR|  at:" $log | sort | uniq -c | sort -rn | head -12
