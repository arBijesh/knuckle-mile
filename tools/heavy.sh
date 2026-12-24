#!/bin/zsh
# heavy.sh <command...>: queue for Godot, Blender and other heavy jobs. At most 3 run at once,
# and only one project import. Waits for a free slot, then runs the command and returns its exit code.
# A job that already holds a slot runs its own heavy.sh calls at once; waiting for a second slot would block forever.
[[ -n "$HEAVY_HELD" ]] && exec "$@"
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
