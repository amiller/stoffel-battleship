# stoffel-battleship

Battleship on [Stoffel MPC](https://github.com/Stoffel-Labs/stoffel), built as a field experiment (2026-07-09). Two iterations plus an MP-SPDZ port of the same protocol for comparison.

## Layout

- `v0/` — one MPC run per shot. Defender (client 0) submits a 4x4 board as 16 secret cells, shooter (client 1) submits a shot index (opened — shots are public in battleship). Cheat rejection = in-MPC assert that the ship-cell count is exactly 3. Caveat: the board is re-submitted every run, so nothing binds the defender to the previous layout between shots.
- `v1/` — full board-validity proof inside the MPC. Placement (2-cell ship + 1-cell ship) arrives as three one-hot 16-vectors plus an orientation bit (49 secret inputs). Every placement rule is a polynomial that must equal zero (bit checks, one-hot sums, pairwise-overlap dot products, contiguity/bounds via shifted vectors); all violations are folded into one accumulator with fresh joint-random field elements and a single opened field element yields the verdict (cheating board passes with probability ~1/|F|).
- `mp-spdz/battleship.mpc` — the v1 protocol ported to MP-SPDZ for a like-for-like cost comparison.

- `v1/src/main_batched.stfl` — the same validity circuit restructured into two `Share.batch_mul` calls (113 rule products, then 71 poison masks): 184 rounds / 516 ms -> 2 rounds / 7 ms online, after gabearro's threshold-ECDSA gist made the idiom point. Semantics re-verified (valid board accepted + hit; cheat rejected).

See [FIELD-REPORT.md](FIELD-REPORT.md) for all measurements: triple economy, trust-model wait thresholds, the MP-SPDZ bake-off table, and the issues found along the way.

## Running

Requires `stoffel` 0.1.1 built from source (needs a recent Rust nightly — `ruint@1.19` wants rustc ≥ 1.90). Default local topology: 5 parties, threshold 1 (HoneyBadger backend enforces n ≥ 4t+1).

```sh
cd v1
./play.sh 5 h 12 6        # ship A at cells 5-6 (horizontal), ship B at 12, shoot cell 6 -> HIT
./test-cheats.sh          # 5 invalid boards, all must be rejected
```

`stoffel check` / `stoffel build` / `cargo run` work per subproject as usual. Local runs can't combine `--input` entry args with `--client-input`, so the shot goes through ClientStore too. Client-input mask delivery occasionally hangs with larger input counts (fine ≤16 inputs, flaky above); the scripts work around it with a 20s-timeout retry loop.

## Measured (v1, local 5-party)

- 184 multiplications per party per run, matching the static count of the circuit; 2.9ms avg online, ~5s wall including setup.
- All 5 cheat boards rejected (overlap, non-contiguous, orientation=2, two-hot vector, row wrap); valid-board hits/misses correct.

## MP-SPDZ comparison (same circuit, MP-SPDZ 0.4.3)

All four systems agree on 184 triples.

| system | online | wall |
|---|---|---|
| Stoffel (HoneyBadger, n=5 t=1) | 530ms | ~5s |
| shamir (n=3) | 9.1ms | 0.13s |
| mal-shamir (n=3) | 44.7ms | 0.20s |
| MASCOT (n=2) | 93.7ms | 0.28s |

The online gap is architectural: MP-SPDZ's compiler batches the circuit into 5 rounds, while the Stoffel VM issues 184 sequential multiply calls (`Share.batch_mul` exists but is manual). Cheat rejection also differs: MP-SPDZ aborts on a bad MAC, Stoffel finishes robustly.
