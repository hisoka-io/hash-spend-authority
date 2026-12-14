# The statements measured here

Every circuit in `circuits/` proves the same note statement and differs only in how the spender shows authority over
the note's `owner` field. `ref/hsa.py` is the reference model of every function; `scripts/execute.sh` checks each
circuit's output against it.

## The note core (row `core`)

```
leaf      = sponge(TAG_LEAF, [owner, value, token, psi])
nullifier = sponge(TAG_NF,   [psi, leaf_index])
```

`sponge` is a Poseidon2 (t = 4, rate 3) sponge with IV = len * 2^64 + tag, the hash of Howl's
`shared/src/sponge.nr`; `TAG_LEAF` and `TAG_NF` are Howl's tag values. The circuits output `leaf` and `nullifier` as
public values. A full spend proves `leaf` is in the tree instead of revealing it; that membership proof is the same
for every row here, so the rows leave it out. In `core`, `owner` is a free witness: the row is the floor under every
authority row.

## Authority rows

| Row | `owner` is | The proof shows | Message bound |
|---|---|---|---|
| `prf_p2` | `sponge(TAG_OWNER, [sk])` | knowledge of `sk` | none needed: the proof binds its public inputs |
| `prf_k`, `prf_k_nr` | `keccak256(sk) mod p` | knowledge of `sk` | as above |
| `wots_p2` | a WOTS+ public key (Poseidon2) | a valid one-time signature on `sponge(TAG_MSG, [nullifier, intent])` | yes |
| `wots_k`, `wots_k_nr` | a WOTS+ public key (Keccak, Howl's construction) mod p | a valid one-time signature on `keccak256(nullifier \|\| intent)` | yes |
| `xmss_p2_h10`, `_h20` | an XMSS root over Poseidon2 WOTS+ leaves | a signature plus an authentication path at a private index | yes |
| `xmss_k_h10`, `_h20` (+ `_nr`) | an XMSS root over Keccak WOTS+ leaves, `keccak256(left \|\| right)` nodes, mod p | as above | yes |

`_nr` circuits run Keccak-f[1600] in plain Noir (ProveKit's csp-benchmarks `keccak_lib`), which any R1CS backend
compiles; the others call the KECCAKF1600 black box through noir-lang/keccak256, which Barretenberg expands natively.
Both give the same digests (`scripts/execute.sh` checks every `_nr` circuit that compiles under the cap).

### WOTS+ parameters

n = 32 bytes (Keccak) or one BN254 field element (Poseidon2), w = 16, len1 = 64, len2 = 3, len = 67, the chain,
base-w and checksum steps of FIPS 205 section 5 and RFC 8391 section 3.1. The Keccak variant is Howl's `WotsKeccak`
word for word: `F(seed, adrs, x) = keccak256(seed || adrs || x)` with `adrs = key * 2^16 + chain * 2^8 + step`, and
`T_len = keccak256(seed || PK_ADRS + key * 2^40 || tops)`, every word a 32-byte big-endian slot. The Poseidon2 variant
keeps the layout with `F = sponge(TAG_CHAIN, [seed, adrs, x])` (one permutation) and
`T_len = sponge(TAG_PK, [seed, PK_ADRS + key * 2^40, tops])` (23 permutations). For a Poseidon2 message the 64
message digits are the nibbles of the field element's 32-byte big-endian form, so the top digit is at most 3.

Inside a circuit the digit of each chain is a witness, so each chain computes all 15 steps and keeps the ones at or
above its digit: 1,005 chain hashes per signature whatever the message, plus `T_len` and the message hash. On the EVM
the verifier walks only `15 - d` steps per chain, so its gas depends on the digest.

### XMSS

The one-time key at index `i` is WOTS+ key `i` of the same seed (`adrs` carries the index), and its public key is the
leaf at position `i`. The index is private in the circuit (it would link spends otherwise) and range-checked to
`h` bits by the path's bit decomposition. The fixtures in `ref/gen.py` give paths whose siblings are hashes of their
position: the circuit sees only the path, so the statement and its cost equal those of a fully generated tree, and
generating 2^20 one-time keys in Python is not needed to measure it.

## What each row buys (INFERRED, from the statements above)

Inside a zero-knowledge spend, the proof already shows knowledge of a hash preimage. The PRF row is that: `owner =
H(sk)` gives authority from a hash alone, for any number of spends, with no state to keep, at 74 UltraHonk gates or
269 R1CS over the note core (MEASURED, RESULTS.md). Its soundness is the proof system's soundness plus the hash's
preimage resistance. Tornado Cash and Zcash Sprout (`a_pk = PRF(a_sk)`) use this pattern, and Zcash's ZIP 2005 keeps a
hash-derived spend secret committed in each note for a future recovery proof.

A signature inside the circuit costs about 85,000 gates (Poseidon2) to 17.9 million (Keccak) more, and adds the
one-time-key state of `docs/STATEFULNESS.md`. It buys three things the PRF row cannot give:

1. **Delegated or hardware signing.** The device that holds the key signs a message (the nullifier and intent); a
   different machine builds the proof from the signature. With the PRF row, the prover must hold `sk` itself.
2. **A proof-free path.** The same WOTS+ key can be checked on the EVM without any proof (98,243 gas for Howl's Keccak
   WOTS+, MEASURED), as Howl's hash-exit test contract at b17ae056 does. A PRF key has no such check without
   revealing `sk`.
3. **One key for both paths.** A note whose `owner` is a WOTS+ or XMSS public key can be spent privately in a proof
   and, if the proof system is ever retired, by a public signature check. Keccak keys suit the EVM path (Keccak is
   native there); Poseidon2 keys suit the circuit (18.1M gas per WOTS+ check on the EVM, MEASURED, against 85,412
   gates in UltraHonk).
