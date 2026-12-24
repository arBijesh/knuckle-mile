#!/bin/zsh
# release_test.sh <venue> <seconds>: exports the Mac app, then races it with the real controls.
cd "${0:A:h}/.."; v=${1:-gullcoast}; s=${2:-200}; out=${3:-ride 3}; app="$PWD/build/$out/Knuckle Mile.app"; pics="$PWD/build/appshots4"
# Godot turns .csv files into translations, so the game ships plain copies of the credits.
python3 -I tools/copy_credits.py
HEAVY_FIRST=1 tools/heavy.sh timeout -k 5 900 godot --headless --path . --export-release macOS "$app" > build/export3.log 2>&1; echo "export exit $?"
grep -E "SCRIPT ERROR|Parse Error|Failed to load script" build/export3.log | sort | uniq -c | head
codesign --verify --deep "$app" && echo "signature ok"; du -sh "$app"
mkdir -p build/appshots4
HEAVY_FIRST=1 tools/heavy.sh timeout -k 5 700 "$app/Contents/MacOS/Knuckle Mile" --log-file "$PWD/build/app_run4_godot.log" --resolution 1280x720 -- autotest venue=$v tier=1 seconds=$s every=20 hands=1 shots="$pics" > build/app_run4.log 2>&1; echo "app exit $?"
grep -E "AUTOTEST" build/app_run4_godot.log | cut -c1-260; grep -E "ERROR|WARNING" build/app_run4_godot.log | sort | uniq -c | sort -rn | cut -c1-220 | head -15
ls -la "$pics"; uptime
