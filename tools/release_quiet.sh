#!/bin/zsh
# release_quiet.sh "<folder>" [seconds]: exports the Mac app and races the packaged app on all five tracks without a window.
cd "${0:A:h}/.."; out=$1; s=${2:-45}; app="$PWD/build/$out/Knuckle Mile.app"; log="$PWD/build/$out"; mkdir -p "$log"
python3 -I tools/copy_credits.py
HEAVY_FIRST=1 tools/heavy.sh timeout -k 5 900 godot --headless --path . --export-release macOS "$app" > "$log/export.log" 2>&1; echo "export exit $?"
grep -E "SCRIPT ERROR|Parse Error|Failed to load|ERROR" "$log/export.log" | sort | uniq -c | head
codesign --verify --deep "$app" && echo "signature ok"; du -sh "$app"
[[ -n "$NO_RACE" ]] && exit
for v in saltpan cutter pinehollow gullcoast ironside; do
  ( l="$log/$v.log"; tools/heavy.sh timeout -k 5 170 "$app/Contents/MacOS/Knuckle Mile" --headless --fixed-fps 60 -- autotest venue=$v tier=1 seconds=$s hands=1 > "$l" 2>&1
    echo "$v exit $? $(grep -E 'AUTOTEST t=' "$l" | cut -c1-110)"; grep -E "SCRIPT ERROR|Failed|Cannot" "$l" | sort | uniq -c | head -5 ) &
done; wait
