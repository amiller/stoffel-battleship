#!/usr/bin/env bash
# usage: ./play.sh <shipA-start 0-15> <h|v> <shipB-cell 0-15> <shot 0-15>
# Retries transient stalls (client-input mask delivery occasionally hangs); a clean run takes ~5s.
set -euo pipefail
a=$1; ori=$2; b=$3; shot=$4
if [ "$ori" = h ]; then o=0; a2=$((a+1)); else o=1; a2=$((a+4)); fi
flags=()
for ((i=0;i<16;i++)); do flags+=(--client-input "0=$([ $i -eq $a ] && echo 1 || echo 0)"); done
for ((i=0;i<16;i++)); do flags+=(--client-input "0=$([ $i -eq $a2 ] && echo 1 || echo 0)"); done
for ((i=0;i<16;i++)); do flags+=(--client-input "0=$([ $i -eq $b ] && echo 1 || echo 0)"); done
flags+=(--client-input "0=$o" --client-input "1=$shot")
for att in 1 2 3 4 5 6 7 8 9 10; do
  out=$(timeout 20 stoffel run "${flags[@]}" --expected-output-clients 2 --timeout-secs 18 2>err.log | tail -1) || true
  if grep -q "board rejected" err.log; then echo "shot $shot: board REJECTED"; exit 3; fi
  case "$out" in
    1) echo "shot $shot: HIT"; exit 0;;
    0) echo "shot $shot: miss"; exit 0;;
  esac
done
echo "shot $shot: no clean run in 10 attempts"; exit 2
