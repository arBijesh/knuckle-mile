#!/bin/zsh
# Sustained-load run, 20 minutes unless --soak=SECONDS is given. The window stays on top; leave it uncovered.
#   tools/perf/soak.sh --venues=ironside
#   tools/perf/soak.sh --venues=ironside --pacing=uncapped     (worst-case heat)
set -u
exec "${0:A:h}/bench.sh" --soak=1200 --presets=High "$@"
