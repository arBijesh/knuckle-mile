#!/bin/zsh
# drive.sh <venue> <seconds> [WxH] [hands]: automatic test race; stops early if a script fails to load.
# The time limit starts when the race starts, not while it waits in the queue.
cd "${0:A:h}/.."; v=$1; log=build/drive_$v${4:+_hands}.log
tools/heavy.sh timeout -k 5 $(( $2 + 200 )) godot --path . --resolution ${3:-1280x720} -- autotest venue=$v tier=1 seconds=$2 every=${EVERY:-6} hands=${4:-0} shots=$PWD/previews/race > $log 2>&1 &
pid=$!
while kill -0 $pid 2>/dev/null; do
  sleep 1
  grep -q "Failed to load script" $log && { sleep 1; kill $pid; break; }
done
wait $pid; code=$?; (( code == 124 )) && echo "TIMED OUT"; echo "exit $code"
grep -E "AUTOTEST|TIMED" $log; grep -E "ERROR|WARNING|  at:" $log | sort | uniq -c | sort -rn | head -${LINES_MAX:-40}
