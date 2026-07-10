# Stoffel MPC — field report

Built `stoffel 0.1.1` from source, ran the dark-pool example over real 5-party HoneyBadger MPC,
instrumented the beaver-triple economy, built two battleship apps as a worked case study, and
bake-offed the same circuit against MP-SPDZ 0.4.3. Every number below came out of an actual run
or a source file. 2026-07-09/10. (HTML version with the interactive dashboards available on request.)

## What was verified

- Golden path: `init → check → build → run` — 5 local parties over QUIC, boolean-circuit template.
- `mpc_dark_pool`: crossing orders → fill 7, non-crossing → 0, through the full coordinator
  ClientStore flow (mask reservation → masked input → per-client output). Online phase 384–399 ms.
- The 13 published agent skills install and mostly work as documented (via `.well-known/agent-skills`).

## Triple economy (measured via `STOFFEL_HB_MULTIPLY_TRACE=1`)

Dark pool, per party per match: 70 secret multiplications. Lazy pool (`TRIPLE_POOL_MULS=64`):
first mul triggers a 66-triple burst (128 ms), ~4 ms/mul steady state, refill burst at mul 67
(49 ms). 132 generated / 70 consumed / 62 discarded at session end without `--preproc-store`.

## Trust & liveness (from source)

| Phase | Waits for | of n=5 | Source |
|---|---|---|---|
| RanDouSha dealing | n = 5 (all) | 5 | `ran_dou_sha/mod.rs:302` |
| RanDouSha OK-vote | n−t | 4 | `ran_dou_sha/mod.rs:309` |
| Open degree-t | 2t+1 | 3 | `batch_recon.rs:223` |
| Open degree-2t | 3t+1 | 4 | `batch_recon.rs:223` |
| Runner preproc barrier | n = 5 (all) | 5 | `stoffel-run` |

So: 2-of-5 crash → no new triples; 1-of-5 crash stalls the offline phase too. Online opens are
robust (HBMPC-style erasure decoding). The offline phase exists (unlike HBMPC-the-paper) but its
liveness is all-n. `n ≥ 4t+1` enforced at `config.rs:246`. Preprocessing stash: LMDB, keyed by
program hash + durable identity + (n, t), cursor-based spend tracking.

## Case study: battleship

Decomposition: shots are public queries on secret state (nearly free); board **validity** is the
real MPC; board **binding** across turns needs persistence/commitments (open — PR #70 / AVSS).

- **v0** (shot resolution, count-checked board): 0 triples, 2 ms online, 3.4 s wall.
- **v1** (full validity proof): defender submits three one-hot 16-vectors + orientation bit
  (49 secret inputs). Every placement rule is a polynomial that must be zero (bits, one-hot sums,
  pairwise-overlap dot products, shift-based contiguity that folds bounds in); all violations fold
  into one accumulator as `r·v` with fresh joint randomness → **one opened field element**,
  soundness ~1/|F|. Cheat matrix all rejected: overlap, non-contiguous, o=2, two-hot, row-wrap.

## Bake-off vs MP-SPDZ (identical circuit, same machine)

All four systems consumed **exactly 184 triples** — one protocol, measured twice.

| | Stoffel hb n=5 t=1 | shamir n=5 t=1 | mal-shamir n=5 t=1 | MASCOT n=2 |
|---|---|---|---|---|
| Rounds | 184 (naive) / **2 (batch_mul)** | 5 | 5 | 5 |
| Multiply time | 516 ms / **7 ms** | 9.1 ms | 44.7 ms | 93.7 ms |
| Wall (clean) | 5 s | 0.13 s | 0.20 s | 0.28 s |
| Data sent | — | 0.63 MB | 2.6 MB | 7.8 MB |
| On cheating | robust — finishes | trusts parties | abort | abort |

**Round 2** (after gabearro's threshold-ECDSA gist): restructuring the validity circuit into two
`Share.batch_mul` calls (113 rule products + 71 poison masks) collapsed 184 rounds / 516 ms to
**2 rounds / 7 ms** — online parity with MP-SPDZ, and bulk provisioning replaces the mid-run
bursts. Semantics re-verified (valid board accepted + hit; cheat rejected). So the gap is idiom,
not architecture: MP-SPDZ's compiler merges rounds automatically and reports exact costs at
compile time ("184 triples, 71 randoms, 3 opens, 5 rounds" in ~2 s, offline); Stoffel makes
round-efficiency the programmer's job with no static feedback. The gist's other point stands
taller: pulling R = k·G from the nonce's AVSS Feldman commitment deletes the open-in-the-exponent
round — the commitment layer is load-bearing for applications, not just auditability. That is
inexpressible from MP-SPDZ's DSL.

For a two-player game, MASCOT with no committee is still the natural deployment. Stoffel's model
engages when the parties are a standing service that must survive a malicious member without
aborting — threshold signing, the dark pool; not battleship.

## Findings to file (drafted, happy to open issues)

1. `rust-toolchain.toml` pins bare `nightly`; `ruint@1.19.0` needs rustc ≥ 1.90 → old nightlies fail mid-build (same mode as #13/#14).
2. `stoffel build --program-info` doesn't exist (it's on `run` only); five published skills reference the wrong command.
3. `STOFFEL_HB_MULTIPLY_TRACE` is undocumented — it's the only window into triple consumption.
4. Party logs only surfaced on failure; `STOFFEL_LOCAL_RUNNER_TEE` exists but is undocumented. Telemetry from a successful run required a deliberately failing assert.
5. Lazy pool ~2× overgeneration (132 gen / 70 used on the dark pool) discarded at exit without `--preproc-store`.
6. Local runs reject `--input` entry args combined with `--client-input` — public+secret input programs must smuggle public values through ClientStore.
7. **Input-mask delivery race**: reservation completes, delivery stalls mid-stream; probability grows with client-input count (16 always fine; 17–28 ≈ 50%; 49 nearly always). Not pool sizing (n_random=104, preprocessing done in 30 ms), not load (parties at 0.3% CPU). Retry loop is the workaround; minimal K-input repro available.

## Open design space (not bugs)

- **Node lobby / operator matchmaking**: coordinator takes a hand-enumerated node list; nothing dynamic.
- **Share handoff (CHURP-shaped)**: no resharing/proactive refresh anywhere; PR #70 epochs fence restarts of the *same* identity.
- **Auditable MPC**: no proofs of computation; AVSS commitments (exposed to StoffelLang) are the natural hook — and the ECDSA gist shows the hook carrying weight.

---
*Andrew Miller (adviser) + agent. Repro artifacts: `battleship-v0/`, `battleship-v1/` (`main.stfl`,
`main_batched.stfl`, `battleship.mpc`), trace logs. HoneyBadger lineage acknowledged with a smile.*
