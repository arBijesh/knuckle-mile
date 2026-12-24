#!/bin/zsh
# Benchmark run. Options are passed to scripts/perf/bench.gd, for example:
#   tools/perf/bench.sh --venues=saltpan,ironside --presets=High,Ultra --seconds=30
# Set KM_APP to an exported .app to measure the release build instead of the project.
# Records macOS's own thermal state and the process memory footprint. Changes no system settings.
set -u
here=${0:A:h}
project=${here:h:h}
out=${KM_OUT:-$HOME/Library/Application\ Support/KnuckleMileBench/$(date +%Y-%m-%d_%H-%M-%S)}
mkdir -p "$out"

if [[ -n ${KM_APP:-} ]]; then
	bins=("$KM_APP"/Contents/MacOS/*(N))
	(( $#bins )) || { print -u2 "No program inside $KM_APP"; exit 1 }
	cmd=("$bins[1]")
else
	cmd=(${GODOT:-godot} --path "$project")
fi

"${cmd[@]}" res://scenes/bench.tscn -- "--out=$out" "$@" > "$out/log.txt" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null' INT TERM

start=$SECONDS
echo "elapsed_s,thermal_state,footprint_mb,peak_mb" > "$out/system.csv"
# thermal_state: 0 nominal, 1 fair, 2 serious, 3 critical
while kill -0 $pid 2>/dev/null; do
	th=$(osascript -l JavaScript -e 'ObjC.import("Foundation"); $.NSProcessInfo.processInfo.thermalState' 2>/dev/null)
	fp=$(footprint -p $pid 2>/dev/null | awk '/phys_footprint(_peak)?:/ {v=$2; if ($3=="GB") v*=1024; if ($3=="KB") v/=1024; r=r "," int(v)} END {print r}')
	[[ -n $fp ]] && echo "$((SECONDS - start)),$th$fp" >> "$out/system.csv"
	# Often in the first minute so short runs are covered, then rarely so the sampling costs nothing.
	(( SECONDS - start < 60 )) && gap=4 || gap=${KM_SAMPLE_S:-20}
	for _ in {1..$gap}; do kill -0 $pid 2>/dev/null || break; sleep 1; done
done
wait $pid
code=$?
awk -F, 'NR>1 {if ($2>t) t=$2; if ($4>m) m=$4} END {printf "Highest macOS thermal state %d (0 nominal, 1 fair, 2 serious, 3 critical); peak memory footprint %d MB (limit 6144)\n", t, m}' \
	"$out/system.csv" >> "$out/summary.txt"
cat "$out/summary.txt"
grep -E "^(ERROR|SCRIPT ERROR|WARNING)" "$out/log.txt" | sort | uniq -c | head -20
echo "Files: $out"
exit $code
