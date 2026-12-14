# REPRODUCE

Tools for the saved results: nargo 1.0.0 (noirc `275d3ab1`), bb 5.3.0, provekit-cli from `scripts/fetch-prover.sh`
(ProveKit 5ecf4c7 + whir d2b1652 + `patches/`, sha256 in `patches/SHA256SUMS`), forge 1.3.2 with solc 0.8.28,
Python 3 (standard library only), GNU time. Set `NARGO`, `BB` and `PROVEKIT` to your binaries; `NARGO` and `BB`
default to `~/.nargo-versions/1.0.0/bin/nargo` and `~/.bb-versions/5.3.0/bb`. Run heavy steps under a memory cap
(the saved runs used a 10 GB cgroup cap, `systemd-run --user --scope -p MemoryMax=10G -p MemorySwapMax=0`).

## 0. Fetch

```
bash scripts/fetch-deps.sh          # noir-lang/keccak256 and ProveKit's keccak_lib at pinned commits, sha256-checked
bash scripts/fetch-forge-std.sh     # forge-std v1.9.7 into sol/lib
bash scripts/fetch-prover.sh        # only for R1CS counts and ProveKit proving: builds _ext/prover/provekit-cli (Rust)
```

## 1. Correctness (about two minutes for check.sh, about two more for plant-check.sh)

```
bash scripts/check.sh
```
Python known answers for Keccak-256 and Poseidon2 (`ref/test_*.py`); `ref/gen.py` writes every `Prover.toml`,
`circuits/expected.json` and `sol/fixtures/wots.json` from fixed inputs; `nargo execute` on 23 circuits, each output
compared to `ref/hsa.py` (expect 23 `OK` lines); `scripts/negative.sh` (expect `wots_k key 2^20-1 executes` and
`wots_k key 2^20 refused`); `forge test` (expect 6 passed and 6 `GAS` lines equal to RESULTS.md section 4).

`bash scripts/plant-check.sh` plants 9 bugs one at a time and expects `plants caught: 9 of 9`.

`python3 -I ref/steps.py 20000 1` prints the exact distribution of EVM chain steps over random digests and a seeded
sample (expect `results/steps/steps-20000-seed1.log`).

## 2. Circuit size

```
bash scripts/gates.sh runs/gates                       # UltraHonk gates, 14 circuits
bash scripts/gates.sh runs/gates-slices chains1_k chains4_k wots_k xmss_k_h10
PROVEKIT=_ext/prover/provekit-cli bash scripts/r1cs.sh runs/r1cs        # 11 circuits
PROVEKIT=_ext/prover/provekit-cli bash scripts/r1cs.sh runs/r1cs-slices chains1_k_nr chains4_k_nr
python3 -I ref/derive.py runs/gates/gates.tsv runs/gates-slices/gates.tsv -- runs/r1cs/r1cs.tsv runs/r1cs-slices/r1cs.tsv
```
The saved slice run also re-counted `wots_k` and `xmss_k_h10` after a refactor of the chain code; the
slice command above includes them so its output equals `results/gates/20261214T0448Z-slices/gates.tsv` row for row
(their values equal the main run). Counts are deterministic for a given nargo, bb and ProveKit: they must equal `results/gates/*/gates.tsv`,
`results/r1cs/*/r1cs.tsv` and `results/DERIVED.txt`. `scripts/r1cs.sh <dir> wots_k_nr` (and `xmss_k_h10_nr`,
`xmss_k_h20_nr`) reproduces the cap hits recorded in `results/r1cs/*_nr/CAP-HIT.md` under a 10 GB cap (each needs more
memory than that to compile). The `provekit-cli sha256` line in `versions.txt` identifies the binary of the saved
runs only: a build from `scripts/fetch-prover.sh` on another machine can hash differently and still give the same
counts.

## 3. Proving (about 10 minutes)

```
bash scripts/prove.sh uh runs/prove 3 core prf_p2 prf_k wots_p2 xmss_p2_h10 xmss_p2_h20
PROVEKIT=_ext/prover/provekit-cli bash scripts/prove.sh pk runs/prove 3 core prf_p2 wots_p2 xmss_p2_h10 xmss_p2_h20 prf_k_nr
```
UltraHonk proof sizes are fixed by the circuit and must match `results/prove/20261214T0513Z/summary.tsv`. ProveKit
proof sizes vary from run to run (the `hints` part of the proof differs); `prove.sh pk` records min/max over the reps.
Run 1 spreads 1.0% to 2.8% (`results/prove/20261214T0513Z/pk-proof-sizes.tsv`, from `scripts/pk-sizes.sh
<circuit>-pk`) and the two saved runs together up to 3.7% (RESULTS.md section 3). Times and RSS move with machine load
(the saved runs shared the machine with other jobs), so compare times only between runs on the same idle machine. The
ProveKit XMSS rows peaked at 9.8 GiB RSS, close to a 10 GiB cap.

The patched prover reads its profile from `PK_SEC`, `PK_RATE`, `PK_FOLD0`, `PK_FOLD`, `PK_POW`, `PK_DIGEST_BYTES`,
`PK_DEDUP` and `PK_ELIDE`, which `scripts/prove.sh` sets. The patches also carry lab and debug switches, each read
from an environment variable and off unless set: `PK_FORGE_PI`, `PK_FORGE_SPARTAN`, `PK_FORGE_SC` and `PK_CWFORGE`
(deliberately forged public inputs, proofs and codewords, for testing that the verifier rejects them), `PK_TRACE`,
`PK_DUMP`, `PK_RELAYOUT*`, `PK_SCHED`, `PK_KNEE`, `PK_CZK_RATE`, `PK_CWLOG`, `PK_PAIRCFG`, `PK_SIZESTAT`, `PK_SIZESEQ` and
`PK_VSEQ`, plus an `evm-export` subcommand. `scripts/prove.sh` sets none of them; keep them unset in your shell when
reproducing the saved runs.

## 4. EVM gas

`(cd sol && forge test -vv)` prints `GAS <row> <gas>` for each verifier on the fixtures; the numbers are exact for a
given solc and settings (`sol/foundry.toml`).
