#!/bin/zsh
# heavy.sh <command...>: queue for Godot, Blender and other heavy jobs. At most 3 run at once,
# and only one project import. Waits for a free slot, then runs the command and returns its exit code.
# A job that already holds a slot runs its own heavy.sh calls at once; waiting for a second slot would block forever.
# While build/slots/no_windows exists the user is working: no job may open a window.
if [[ -e "${0:A:h}/../build/slots/no_windows" && "${(L)*}" == *godot* && " $* " != *" --headless "* && " $* " != *" --export"* ]]; then
  print -u2 "heavy.sh: the user is working on this Mac. Run godot with --headless; window tests are off for now."; exit 75
fi
[[ -n "$HEAVY_HELD" ]] && exec "$@"
# The user's own game always goes first: nothing starts while it is running.
while pgrep -f '^/Applications/Knuckle Mile.app/' >/dev/null; do sleep 10; done
export HEAVY_HELD=1
dir="${0:A:h}/../build/slots"; mkdir -p "$dir"
slots=(job1 job2 job3); [[ " $* " == *" --import "* ]] && slots=(import)
# HEAVY_FIRST=1 (release tests only): goes next, and no new job starts until it has finished.
zmodload zsh/system; [[ -e "$dir/first" ]] || : > "$dir/first"
[[ -n "$HEAVY_FIRST" ]] && zsystem flock -f hold "$dir/first"
while true; do
  if [[ -z "$HEAVY_FIRST" ]]; then
    zsystem flock -t 0 -f peek "$dir/first" 2>/dev/null || { sleep 2; continue; }
    zsystem flock -u $peek
  fi
  for s in $slots; do
    /usr/bin/lockf -s -k -t 0 "$dir/$s" /bin/zsh -c 'print -r -- ran > "$1"; shift; exec "$@"' _ "$dir/$s.$$" "$@"; code=$?
    if [[ -e "$dir/$s.$$" ]]; then command rm -f "$dir/$s.$$"; exit $code; fi
  done
  sleep 2
done
