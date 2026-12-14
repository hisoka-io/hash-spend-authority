# RESULTS

Tags: **MEASURED** (run here; command and saved output named), **DERIVED** (arithmetic on measured inputs, formula
shown), **READ** (cited source), **INFERRED** (reasoning). Tools: nargo 1.0.0, bb 5.3.0 (`bb gates -t evm`,
`bb prove -t evm`), provekit-cli built by `scripts/fetch-prover.sh` (ProveKit 5ecf4c7 + whir d2b1652 + patches),
forge 1.3.2 with solc 0.8.28 (`cancun`, optimizer 100 runs). All runs on one shared 16-core machine under a 10 GB
per-job memory cap.

## 1. Correctness

| Check | Result | Tag | Evidence |
|---|---|---|---|
| Circuit outputs equal the Python reference (`ref/hsa.py`) | 23 of 26 circuits; the other 3 (`wots_k_nr`, `xmss_k_h10_nr`, `xmss_k_h20_nr`) are stopped by the 10 GB cap in `nargo compile` (section 2) | MEASURED | `bash scripts/execute.sh`; `results/check-20261214-fix.log` |
| `wots_k` refuses a one-time key index of 2^20 (the bound that keeps the chain and public-key addresses apart) and accepts 2^20 - 1 | 2 of 2 | MEASURED | `bash scripts/negative.sh`; `results/check-20261214-fix.log` |
| Howl's `WotsKeccak.sol` (unchanged copy) recovers the reference's Keccak WOTS+ key; the Poseidon2 and XMSS Solidity verifiers recover theirs; a flipped message gives a different key | 6 of 6 forge tests | MEASURED | `results/sol/forge-test-20261214T0512Z.log` |
| Planted bugs caught (chain select in both hashes, checksum digit, XMSS level tag, reference PK address, Solidity tag, Howl PK address, XMSS node order, `wots_k` key range widened to 2^64 - 1), each restored by sha256 and green again | 9 of 9 | MEASURED | `results/plants-20261214-fix.log`, `scripts/plant-check.sh` |
| Keccak WOTS+ in the circuit equals the construction of Howl's `WotsKeccak.sol` | follows from the two rows above: the circuit and Howl's Solidity agree with one reference on the same signature | DERIVED | |

## 2. Circuit size

`core` is the note leaf and nullifier alone; every other row adds its authority to the same core (docs/DESIGN.md).
UltraHonk counts are `circuit_size` from `bb gates`; R1CS counts are `TOTAL CONSTRAINTS` from
`provekit-cli circuit-stats`, before and after ProveKit's Gaussian elimination.

| Row | UltraHonk gates | R1CS (before / after) | Tag |
|---|---:|---:|---|
| core | 245 | 810 / 792 | MEASURED |
| PRF, Poseidon2 | 319 | 1,079 / 1,056 | MEASURED |
| PRF, Keccak (black box for UltraHonk, plain Noir for R1CS) | 40,618 | 181,167 / 157,336 | MEASURED |
| WOTS+ w=16, Poseidon2 | 85,412 | 283,747 / 277,350 | MEASURED |
| XMSS h=10, Poseidon2 | 86,206 | 286,488 / 280,020 | MEASURED |
| XMSS h=20, Poseidon2 | 86,999 | 289,228 / 282,690 | MEASURED |
| WOTS+ w=16, Keccak (Howl's construction) | 17,910,152 | 112,240,643 / 88,703,284 | MEASURED / DERIVED |
| XMSS h=10, Keccak | 18,084,422 | about 113,385,763 / 89,608,117 | MEASURED / DERIVED |
| XMSS h=20, Keccak | 18,258,645 | about 114,530,883 / 90,512,950 | MEASURED / DERIVED |

The UltraHonk Keccak rows sit on a floor: `prf_k` and the one-block slices `kf32`, `kf64` and `kf96` all report
40,618 gates, because the Keccak black box's lookup tables set the circuit size. The `prf_k` row therefore absorbs the
245-gate core and its PRF gates, and its difference from `core` is not comparable with the 74-gate Poseidon2 PRF
(MEASURED, `results/gates/20261214T0426Z/gates.tsv`). The fixed cost O below includes that floor.

Saved outputs: `results/gates/20261214T0426Z/gates.tsv`, `results/gates/20261214T0448Z-slices/gates.tsv`,
`results/r1cs/20261214T0435Z/r1cs.tsv`, `results/r1cs/20261214T0448Z-slices/r1cs.tsv`.

**Authority over the note core** (DERIVED: row minus `core`): PRF 74 gates / 269 R1CS; WOTS+ Poseidon2 85,167 gates /
282,937 R1CS. One XMSS level adds 79.3 gates / 274 R1CS with Poseidon2 and 17,422.3 gates with Keccak (DERIVED:
(h20 - h10) / 10).

**Why the Keccak R1CS rows are DERIVED.** `nargo compile` of the three plain-Noir Keccak circuits was stopped by the
10 GB cap: `wots_k_nr` (1,023 Keccak-f[1600] permutations) after 196 s, `xmss_k_h10_nr` after 167 s and
`xmss_k_h20_nr` after 212 s, each with scope result `oom-kill` (MEASURED: `results/r1cs/20261214T0438Z-wots_k_nr/`,
`results/r1cs/20261214T0853Z-xmss_k_h10_nr/` and `results/r1cs/20261214T0853Z-xmss_k_h20_nr/`, `CAP-HIT.md` in each).
Their counts come from slices that do compile
(`ref/derive.py`, output `results/DERIVED.txt`):

```
m = (kf2208 - kf32) / 16          one more Keccak-f block
O = kf32 - m                       fixed cost of the first Keccak call
s = (chains4_k - chains1_k) / 3    one more 15-step chain
WOTS+ = chains1_k + 66 s + (kf2208 - O) + (kf64 - O) + core
XMSS  ~  WOTS+ + h (kf64 - O)      one 64-byte hash per level; path selection not counted
```

The same formula on the UltraHonk counts, where the full circuit is measured, predicts 17,893,089 gates against
17,910,152 measured: 0.095% low (DERIVED, calibration). The XMSS Keccak R1CS rows are therefore estimates, about
and at least h x 114,512 R1CS above the WOTS+ estimate; they are not strict lower bounds, since the WOTS+ term they
add to is itself an extrapolation. Slice values, R1CS before optimisation: m = 113,974,
O = 66,056, s = 1,643,330 (MEASURED inputs, DERIVED values).

## 3. Proving

Two runs of `scripts/prove.sh` on the same shared machine with other jobs running, three proofs per row each: run 1
(`results/prove/20261214T0513Z/summary.tsv`) and run 2 from a fresh clone
(`results/prove/20261214T1401Z/summary.tsv`). Each file holds min/median/max wall seconds; the table gives the two
medians, the peak RSS over both runs and the proof size. The times are indicative only: under different load the same
row moved by up to 3.5x between the runs (UltraHonk XMSS h=10: 1.20 s, then 4.25 s), so neither run is a benchmark
until an idle-machine run. RSS agrees within 4% between the runs. UltraHonk: `bb prove -t evm` (ZK, EVM transcript),
size of the proof file; sizes are fixed by the circuit and equal in both runs. ProveKit: ZK witness, Keccak
transcript, the profile set in `scripts/prove.sh` (`PK_SEC=100 PK_RATE=8 PK_FOLD0=4 PK_FOLD=4 PK_POW=28
PK_DIGEST_BYTES=25`), raw proof bytes before zstd. These profile values are inputs to ProveKit's parameter planner;
the rows measure cost, and the soundness level a profile reaches is a separate analysis outside this repository.
ProveKit sizes vary from proof to proof because the `hints` part of the proof differs, so the ProveKit column gives
min to max over the six proofs of both runs: about 88 kB for the small rows and about 144 to 152 kB for the others,
spread up to 3.7% (run 1: `results/prove/20261214T0513Z/pk-proof-sizes.tsv` from `scripts/pk-sizes.sh`; run 2: the
min/max column of its summary). All proofs verified.

| Row | UltraHonk median s (run 1 / run 2) | UltraHonk RSS | UltraHonk proof B | ProveKit median s (run 1 / run 2) | ProveKit RSS | ProveKit proof B |
|---|---|---:|---:|---|---:|---:|
| core | 0.32 / 0.64 | 26.7 MiB | 5,696 | 17.06 / 25.07 | 99.5 MiB | 86,016 to 88,479 |
| PRF, Poseidon2 | 0.36 / 0.46 | 26.8 MiB | 6,080 | 9.32 / 10.35 | 100.2 MiB | 86,292 to 89,472 |
| PRF, Keccak | 1.96 / 2.40 | 81.3 MiB | 8,768 | 20.96 / 16.53 | 4.90 GiB | 143,650 to 146,590 |
| WOTS+, Poseidon2 | 2.38 / 4.36 | 152.9 MiB | 9,152 | 26.35 / 22.36 | 5.06 GiB | 145,424 to 147,324 |
| XMSS h=10, Poseidon2 | 1.20 / 4.25 | 154.5 MiB | 9,152 | 36.18 / 31.80 | 9.79 GiB | 147,833 to 151,952 |
| XMSS h=20, Poseidon2 | 1.72 / 4.80 | 153.4 MiB | 9,152 | 36.39 / 24.27 | 9.82 GiB | 148,279 to 151,041 |
| WOTS+, Keccak | stopped by the 10 GB cap after 97 s (run 1) | | | not compiled (section 2) | | |

Times, RSS and sizes MEASURED; the ranges and peaks over the two runs DERIVED (RSS is GNU time's KiB in the TSV,
shown here in MiB and GiB). The ProveKit time for the smallest circuits is mostly the
28-bit proof-of-work grind of this profile (INFERRED: `core`, 810 R1CS, takes as long as circuits 100 times larger).
The UltraHonk cap hit is recorded in `results/prove/20261214T0513Z/wots_k-uh/CAP-HIT.md`; a 17.9M-gate circuit needs
a 2^25 trace.

## 4. Verifying on the EVM (no proof)

Execution gas inside the library call (`gasleft` before and after; calldata, call and ABI decoding not included),
forge, one fixture each. Saved output: `results/sol/forge-test-20261214T0512Z.log`.

| Verifier | Execution gas (MEASURED) | Signature + path calldata (DERIVED) | Tag |
|---|---:|---:|---|
| WOTS+ Keccak (Howl's `WotsKeccak.publicKey`) | 98,243 | 2,144 B | MEASURED / DERIVED |
| XMSS h=10, Keccak | 101,304 | 2,464 B | MEASURED / DERIVED |
| XMSS h=20, Keccak | 104,304 | 2,784 B | MEASURED / DERIVED |
| WOTS+ Poseidon2 (`sol/src/WotsPoseidon2.sol`) | 18,112,526 | 2,144 B | MEASURED / DERIVED |
| XMSS h=10, Poseidon2 | 18,442,731 | 2,464 B | MEASURED / DERIVED |
| XMSS h=20, Poseidon2 | 18,772,877 | 2,784 B | MEASURED / DERIVED |

The calldata column is arithmetic: 67 chain values of 32 bytes (67 x 32 = 2,144 B) plus 32 bytes per XMSS
authentication-path level (2,144 + 32 h), before ABI encoding (DERIVED).

The EVM walks `15 - d` steps per chain, so gas depends on the digest: the Keccak fixture walks 510 steps and the
Poseidon2 fixture 525. Over a uniformly random 32-byte digest the total is C + 45 minus the digit sum of the checksum
C, so it runs from 45 (C = 0) to 990 (C = 960) with an exact mean of 505.92; the 0.01% and 99.99% quantiles are 375
and 645 (DERIVED, exact distribution, `python3 -I ref/steps.py 20000 1`, `results/steps/steps-20000-seed1.log`). A
seeded sample of 20,000 digests (seed 1) gives a mean of 505.84 and a range of 375 to 645 (MEASURED, same log); the
sample range depends on the sample. The Poseidon2 message is a field element, so its top digit is at most 3 and its
distribution differs slightly. Calldata at 64 gas per byte (READ: EIP-7976, status Last Call, read 2026-12-14;
eth-verifier-costs applies it in its Glamsterdam rule set, RESULTS.md lines 9 and 23 at
https://github.com/hisoka-io/eth-verifier-costs/blob/bbcf4ae47ab5f8ac794617bbb913edb48c31648f/RESULTS.md) is 137,216
gas for a WOTS+ signature and 178,176 for XMSS h=20 (DERIVED). Under EIP-7976 that floor is a minimum on the whole
transaction, `max(21,000 + standard calldata + execution, 21,000 + 64 gas per byte)` in the EIP's own text (with
EIP-2780, as eth-verifier-costs applies Glamsterdam, the base of a call is 15,000), not an addition to execution gas.
For the Keccak WOTS+ verifier the two terms are close (98,243 execution plus at most 34,304 standard calldata at 16
gas per byte, against 137,216), so which one binds depends on the call and decoding overhead not measured here
(INFERRED; transaction gas is a next measurement).

## 5. Next measurements

- WOTS+ Keccak prove time and proof size in both backends: both stop at the 10 GB cap here.
- Prove times on an idle machine.
- Target-sum Winternitz (leanSig) and SPHINCS-style rows; w other than 16.
- Gas over many digests (one fixture per verifier above) and `eth_simulateV1` transaction gas.
- Android and browser proving.
