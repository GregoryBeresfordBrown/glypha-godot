#!/bin/zsh
# Records the games the new core is tested against: tests/traces/*.trace.
# Each line below is: policy seed level lives steps.
set -e
cd "$(dirname "$0")"
./build.sh
OUT=../tests/traces
# Records are written over, never deleted: take one off the list below and its file stays until you remove it.
while read -r policy seed level lives steps; do
  [ -z "$policy" ] && continue
  ./build/recorder $policy $seed $level $lives $steps > $OUT/$policy-$seed-level$level.trace
done <<'RUNS'
hunter 1 0 5 20000
hunter 2 0 5 20000
hunter 3 0 5 20000
hunter 4 0 5 20000
hunter 5 0 5 20000
hunter 6 0 5 20000
hunter 11 1 9 20000
hunter 12 2 9 20000
hunter 13 3 9 20000
hunter 14 4 9 20000
hunter 15 7 9 20000
hunter 16 12 9 20000
hunter 17 18 9 20000
hunter 18 33 9 20000
random 21 0 9 20000
random 22 1 9 20000
random 23 2 9 20000
random 24 3 9 20000
random 25 4 9 20000
random 26 9 9 20000
random 27 40 30 12000
walker 31 0 9 20000
walker 32 2 9 20000
walker 33 3 9 20000
walker 34 4 9 20000
walker 35 17 40 14000
idle 41 0 40 14000
idle 42 5 40 14000
idle 43 50 40 14000
random 28 60 30 12000
diver 51 0 30 12000
diver 52 3 30 12000
diver 53 14 30 12000
squatter 61 0 30 12000
squatter 62 2 30 12000
squatter 63 6 30 12000
RUNS
