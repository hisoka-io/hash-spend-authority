# SOURCES

Read 2026-12-13 to 2026-12-14 unless marked. "Reused" means code or data in this repository comes from it (see
NOTICE); "read" means only ideas or figures.

## Code reused

| Source | Licence | What was reused |
|---|---|---|
| Howl, hisoka-io/darkpool at b17ae056 (https://github.com/hisoka-io/darkpool) | Apache-2.0 | `WotsKeccak.sol` (copied unchanged), the WOTS+ construction and chain-secret rule of `packages/wallets/src/keys/wots.ts`, the Poseidon2 sponge of `packages/circuits/shared/src/sponge.nr`, two domain tags |
| noir-lang/keccak256 v0.1.3 (https://github.com/noir-lang/keccak256) | Apache-2.0 | fetched: Keccak-256 over the KECCAKF1600 black box |
| ProveKit csp-benchmarks `keccak_lib` at 5ecf4c7 (https://github.com/worldfnd/provekit) | MIT | fetched: Keccak-f[1600] in plain Noir |
| ProveKit 5ecf4c7 and whir d2b1652 (https://github.com/worldfnd/whir), with the patches in `patches/` | MIT; MIT OR Apache-2.0 | fetched and built: `provekit-cli` for R1CS counts and Spartan + WHIR proving |
| noir-lang/noir `bn254_blackbox_solver` 1.0.0 | MIT OR Apache-2.0 | ported to `ref/poseidon2.py` (constants verbatim, four test vectors) |
| zemse/poseidon2-evm (https://github.com/zemse/poseidon2-evm) | MIT | `sol/src/LibPoseidon2Yul.sol` |
| The Keccak reference, keccak.team | reference text | `ref/keccak.py` written from it |
| forge-std v1.9.7 | MIT OR Apache-2.0 | fetched: test harness |

## Specifications

| Source | What it gave |
|---|---|
| FIPS 205 (SLH-DSA), NIST, August 2024, section 5 | WOTS+ chain, base-w and checksum steps |
| RFC 8391 (XMSS), section 3.1 and 4.1 | WOTS+ and XMSS tree layout |
| RFC 8554 (LMS) | background on stateful hash signatures |
| EIP-7976 (https://eips.ethereum.org/EIPS/eip-7976, read 2026-12-14; as applied in eth-verifier-costs RESULTS.md:9 and :23, row "1,000 zero calldata bytes", https://github.com/hisoka-io/eth-verifier-costs/blob/bbcf4ae47ab5f8ac794617bbb913edb48c31648f/RESULTS.md) | floor of 64 gas per calldata byte, used for the calldata rows; the EIP's formula has a 21,000 base, and eth-verifier-costs' Glamsterdam rule set uses EIP-2780's 15,000 for a call |

## Prior art read (not reused)

| Work | Link | Licence | What it does; how this repository relates |
|---|---|---|---|
| leanSPHINCS (EF) | https://github.com/ethereum/lean-sphincs | Apache-2.0 (README: MIT or Apache-2.0) | Stateless SPHINCS variant over Keccak with WOTS+C; EVM verification, Lean security proof; its README marks it under audit (read 2026-12-14). PR #90, merged 2026-12-14, moved it to 20-byte hashes and new FORS parameters, so this repository quotes no leanSPHINCS size; read sizes from its README at the commit you use. Signature verification on the EVM, not inside a proof. |
| E-SHRINCS, Joseph Poon | https://ethereum-magicians.org/t/e-shrincs-ephemeral-key-post-quantum-accounts-for-ethereum/30740 | none stated | Stateless root plus rolling WOTS+C ephemeral keys from fresh randomness; cited in docs/STATEFULNESS.md. |
| ERC-8553 Chained Winternitz One-Time Keys | https://ethereum-magicians.org/t/erc-8553-chained-winternitz-one-time-keys/30693 | CC0 (ERC text) | WOTS over Keccak, each message commits the next key, time-locked replacement at index + 1; its reuse discussion is cited in docs/STATEFULNESS.md. |
| ERC-8499 Hash-Based Key Derivation from BIP-39 | https://ethereum-magicians.org/t/erc-8499-hash-based-key-derivation-from-bip-39/30375 | CC0 (ERC text) | Per-context one-time keys from a seed; cited for "key index from the seed". |
| EIP-8250 Keyed Nonces for Frame Transactions | https://eips.ethereum.org/EIPS/eip-8250 | CC0 | Nonce keys that a one-time key scheme could use; a keyed-nonce experiment with LMS one-time keys was mentioned in discussion, no public code found by our search. |
| pq-sap (Skanislav, EPF cohort 7) | https://github.com/Skanislav/pq-sap | MIT | A published in-circuit hash-signature figure: SPHINCS-C13 verify in Noir over Keccak, 6,382,753 UltraHonk gates, nargo beta.19 and bb 4.2.0 (`noir/sphincs-c13-verify/README.md` lines 15 and 16 at commit dd18e5f, READ). Its per-Keccak figure (about 14.5k gates per keccak-f, `docs/research/zk-sphincs-frames.md` line 54 at dd18e5f) sits near this repository's 16,577.6 per extra block on nargo 1.0.0 and bb 5.3.0 (MEASURED here; different toolchain and slice method). |
| hash-sig / leanSig (Wagner et al.), ePrint 2025/055 | https://github.com/b-wagn/hash-sig , https://github.com/leanEthereum/leanSig | Apache-2.0 | Generalized XMSS with target-sum Winternitz over small-field Poseidon2; its encodings shorten chains and are a next row for this table. |
| leanVM | https://github.com/leanEthereum/leanVM | Apache-2.0 | XMSS aggregation in a hash-based VM; a different field and proof system. |
| Zcash ZIP 2005, quantum recoverability | https://zips.z.cash/zip-2005 | MIT | Notes bind a hash-derived spend secret for a future recovery proof: the PRF pattern of the `prf_*` rows. |
| ZKNox ETHFALCON, ETHDILITHIUM | https://github.com/ZKNoxHQ/ETHFALCON | MIT | Lattice signature verifiers in Solidity; outside this table (not hash-based). |
| danielduncan/hbms-pqeth; Eshan276/nebulav2 | GitHub | no licence | WOTS/XMSS demos; read only. |
| Kudinov and Nick, "Hash-based signature schemes for Bitcoin", ePrint 2025/2203 | https://eprint.iacr.org/2025/2203 | | Background on stateful and stateless hash signatures for a chain. |

## Search

On 2026-12-13 we searched GitHub code (Noir `wots`, `xmss`, `sphincs`), ethresear.ch, Ethereum Magicians and ePrint
for a side-by-side count of WOTS+, XMSS and a PRF authority over Poseidon2 and Keccak, under both UltraHonk and R1CS,
bound to a shielded note. The closest published in-circuit figure is pq-sap's, above.
