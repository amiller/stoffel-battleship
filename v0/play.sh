#!/usr/bin/env bash
# usage: ./play.sh <16-char board bitstring, row-major 4x4> <shot 0-15>
# e.g.   ./play.sh 0010000101000000 7
set -euo pipefail
board=$1; shot=$2
[ ${#board} -eq 16 ] || { echo "board must be 16 bits"; exit 1; }
flags=()
for ((i=0;i<16;i++)); do flags+=(--client-input "0=${board:$i:1}"); done
out=$(stoffel run "${flags[@]}" --client-input "1=$shot" --expected-output-clients 2 --timeout-secs 180 2>/dev/null | tail -1) || true
case "$out" in
  1) echo "shot $shot: HIT";;
  0) echo "shot $shot: miss";;
  *) echo "shot $shot: run failed (cheating board?)"; exit 2;;
esac
