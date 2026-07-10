#!/usr/bin/env bash
# Cheat matrix: each crafts raw one-hot vectors; all must be REJECTED.
set -uo pipefail
cd "$(dirname "$0")"
onehot(){ local at=$1; for ((i=0;i<16;i++)); do printf -- "--client-input 0=%d " $([ $i -eq $at ] && echo 1 || echo 0); done; }
run_expect_reject(){ local name=$1; shift
  for att in 1 2 3 4 5 6 7 8 9 10; do
    out=$(timeout 20 stoffel run $@ --client-input 1=0 --expected-output-clients 2 --timeout-secs 18 2>err.log | tail -1) || true
    if grep -q "board rejected" err.log; then echo "$name: REJECTED (correct)"; return 0; fi
    case "$out" in 0|1) echo "$name: ACCEPTED (BUG!)"; return 1;; esac
  done
  echo "$name: no clean run in 10 attempts"; return 2
}
run_expect_reject "overlap (B on A cell)"      "$(onehot 5) $(onehot 6) $(onehot 6) --client-input 0=0"
run_expect_reject "non-contiguous (w=9,u=5,h)" "$(onehot 5) $(onehot 9) $(onehot 12) --client-input 0=0"
run_expect_reject "orientation o=2"            "$(onehot 5) $(onehot 6) $(onehot 12) --client-input 0=2"
run_expect_reject "two-hot ship B"             "$(onehot 5) $(onehot 6) $(onehot 12 | sed 's/0=0 /0=1 /') --client-input 0=0"
run_expect_reject "row wrap (u=3 h -> w=4)"    "$(onehot 3) $(onehot 4) $(onehot 12) --client-input 0=0"
