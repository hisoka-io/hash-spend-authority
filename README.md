# hash-spend-authority

What does spend authority built from hashes alone cost for a shielded note, inside a proof and on the EVM? This
repository puts a PRF owner key, WOTS+ (w = 16) and XMSS (heights 10 and 20), each over Poseidon2 and over Keccak-256,
into one note statement (leaf plus nullifier) and counts them under UltraHonk (Barretenberg) and R1CS (ProveKit),
proves the ones that fit a 10 GB budget, and measures the same keys checked on the EVM without a proof. The Keccak
WOTS+ follows the construction of Howl's hash-exit test contract (hisoka-io/darkpool at b17ae056) word for word and
is checked against that contract's Solidity.

**Headline:** over the same note core (245 UltraHonk gates), a Poseidon2 PRF owner key adds 74 gates and a Poseidon2
WOTS+ key adds 85,167; the Keccak WOTS+ takes 17,910,152 gates in total. Checked on the EVM without a proof, the
Keccak WOTS+ costs 98,243 gas and the Poseidon2 WOTS+ 18,112,526. Scope: nargo 1.0.0, bb 5.3.0 and ProveKit 5ecf4c7;
the note statement without its Merkle membership proof (the same for every row); execution gas inside the verifier
for one fixture each.

**Run it:** `bash scripts/fetch-deps.sh && bash scripts/fetch-forge-std.sh`, then `bash scripts/check.sh` (about two
minutes); every command is under "Reproduce in three commands" below.

**Status:** research measurement. Counts, proofs and gas are MEASURED here unless tagged; the plain-Noir Keccak R1CS
rows are DERIVED from slices because the full circuits exceed the 10 GB per-job cap. Idle-machine prove times and
transaction gas are the next measurements. Method, tags and limits: [RESULTS.md](RESULTS.md). Design:
[docs/DESIGN.md](docs/DESIGN.md). One-time key state and recovery: [docs/STATEFULNESS.md](docs/STATEFULNESS.md).

| Authority over the same note | UltraHonk gates | ProveKit R1CS | EVM check without a proof | Tag |
|---|---:|---:|---:|---|
| Note core alone (leaf + nullifier) | 245 | 810 | | MEASURED |
| PRF owner key, Poseidon2 | 319 | 1,079 | | MEASURED |
| WOTS+ w=16, Poseidon2 | 85,412 | 283,747 | 18,112,526 gas | MEASURED |
| XMSS h=20, Poseidon2 | 86,999 | 289,228 | 18,772,877 gas | MEASURED |
| WOTS+ w=16, Keccak (Howl's construction) | 17,910,152 | about 112.2M | 98,243 gas | MEASURED / DERIVED |
| XMSS h=20, Keccak | 18,258,645 | about 114.5M | 104,304 gas | MEASURED / DERIVED |
| UltraHonk prove: PRF / WOTS+ / XMSS-20 (Poseidon2), medians of 3 in each of two shared-machine runs | 0.36 to 0.46 / 2.38 to 4.36 / 1.72 to 4.80 s | | | MEASURED, indicative |

EVM gas is execution inside the verifier for one fixture; calldata (2,144 B per WOTS+ signature) comes on top. Prove
times move with machine load, so the prove row is a range over two runs and an idle-machine run is the next
measurement; RESULTS.md section 3 has both runs. The reading (INFERRED, docs/DESIGN.md): inside a proof, a PRF key
already gives authority from a hash preimage, under the proof system's soundness, for 74 gates over the note core and
needs no state; a WOTS+ or XMSS owner key costs about 85k gates with Poseidon2 and pays for that when the same key must
also be checked without a proof (where Keccak is the cheap hash) or signed by a device that does not prove.

## Reproduce in three commands

```
bash scripts/fetch-deps.sh && bash scripts/fetch-forge-std.sh
bash scripts/check.sh                     # 23 circuits against the Python reference, 1 key-range refusal, 6 forge tests with gas
python3 -I ref/derive.py results/gates/*/gates.tsv -- results/r1cs/20261214T0435Z/r1cs.tsv results/r1cs/20261214T0448Z-slices/r1cs.tsv
```

Needs nargo 1.0.0 (`NARGO`, default `~/.nargo-versions/1.0.0/bin/nargo`), Foundry forge and Python 3. Gate counts,
R1CS counts and proving need bb 5.3.0 and the ProveKit build of `scripts/fetch-prover.sh`; see
[REPRODUCE.md](REPRODUCE.md).

## Builds on

Howl at b17ae056 (hisoka-io/darkpool: the hash-exit test contract `WotsKeccak.sol`, `wots.ts`, the Poseidon2
sponge); noir-lang/keccak256; ProveKit's plain-Noir `keccak_lib`, ProveKit and whir (World Foundation; Arnon,
Chiesa, Fenzi, Yogev); the Noir Poseidon2 solver (Aztec); zemse/poseidon2-evm; FIPS 205 and RFC 8391. Prior art read and compared: leanSPHINCS
(EF), E-SHRINCS (Joseph Poon), ERC-8553, ERC-8499, pq-sap, hash-sig/leanSig, Zcash ZIP 2005. Full list:
[SOURCES.md](SOURCES.md); notices: [NOTICE](NOTICE).

## Licence

MIT OR Apache-2.0 ([LICENSE](LICENSE)); `sol/src/WotsKeccak.sol` is Apache-2.0 and `sol/src/LibPoseidon2Yul.sol` is
MIT, as NOTICE lists.
