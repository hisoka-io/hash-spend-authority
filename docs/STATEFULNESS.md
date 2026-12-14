# One-time keys in a shielded pool: state, recovery and reuse

A WOTS+ key may sign one message. A second message under the same key reveals lower chain positions, and whoever
holds both signatures can sign digests neither of them covered (FIPS 205 section 5; Howl's `wots.ts` says the same in
its `wotsSign` comment). XMSS turns one seed into 2^h one-time keys and so needs a counter: the next unused index.
This note works out what that state means for the rows in this repository. All of it is INFERRED from the
constructions in `docs/DESIGN.md` and the cited designs; nothing here is measured.

## Who sees a signature

| Path | Where the signature goes | Who could exploit a reused key |
|---|---|---|
| Private spend, wallet proves itself | a private witness inside the wallet's own prover | nobody outside the wallet: the proof hides the signature |
| Private spend, delegated prover or hardware signer | the prover machine receives it | the prover, if it ever receives two signatures under one key |
| Proof-free exit (the path of Howl's hash-exit test contract) | calldata, public forever | everyone |

So the reuse rule binds hardest on the public path and on any delegated prover. A wallet that proves for itself and
never exports a signature leaks nothing by reusing a key, but it also gains nothing over the PRF row, which has no
state at all.

## Where the state lives

1. **Key index from the note.** Each note is spent once (its nullifier is published once), so one natural rule is one
   one-time key per note: index = the note's position among the owner's notes, or a hash of the note's nullifier
   truncated to h bits. The second needs h large enough that two of one owner's notes rarely share an index
   (birthday bound: about 2^(h/2) notes before a likely collision, so h = 20 gives about 1,000 notes, DERIVED); a
   collision is a reuse.
2. **Key index from a counter.** The wallet keeps the next index. ERC-8499 derives each one-time key from a BIP-39 seed
   with per-context separation, so a restored seed recovers every key but not the counter.
3. **A fresh key per message, with a stateless fallback.** E-SHRINCS (Magicians, 2026-12-12) draws each ephemeral
   WOTS+C key from fresh randomness and keeps a stateless leanSPHINCS root to recover; a new device or a lost counter
   costs one stateless signature.

## Dropped and replaced transactions

The message a row signs is the nullifier together with the intent (outputs, fee, recipient). If a spend transaction
is dropped or reorged out, the wallet has three choices:

- **Resend the same signed message.** Same nullifier, same intent, same signature: no new signature exists, no reuse.
  This is always safe and works while the intent is still valid (the fee and any deadline still acceptable).
- **Change the intent under the same key.** A fee bump or a new recipient is a second message under one key. On the
  private path it is safe only if no party ever holds both signatures; on the public path it is a reuse.
- **Change the intent under a new key.** The note's `owner` is one fixed key or root, so a new key is only possible
  with XMSS (next index) or with keys bound per note in advance. With one WOTS+ key per note there is no second key:
  either resend or accept the reuse on a private path.

ERC-8553 (chained Winternitz keys, a draft ERC in December 2026) binds each message to the next key and recovers a
lost chain by a 30-day time-locked replacement at index + 1; its review thread records that a restored seed is not
proof that a key is unused, so a restore must skip ahead rather than trust the counter. The same rule fits the XMSS
rows here: after a restore, move the counter past every index that might have been used.

## Recovery from the seed alone

| Row | Seed alone recovers spending? | What else is needed |
|---|---|---|
| PRF | yes | nothing |
| WOTS+, one key per note | yes, if the index rule is a function of the note | the notes (from the chain or a scanner) |
| XMSS with a counter | yes, if the wallet skips ahead past every possibly used index | a safe skip distance |
| Proof-free exit (Howl's hash-exit code at b17ae056) | yes: that code derives 4 one-time keys per address from the seed (`WOTS_KEYS_PER_ADDRESS` in `wots.ts`) and binds their root into the owner's recovery tag | which of the 4 keys were already published on chain |

## Summary for a pool

The PRF row carries no state, costs almost nothing in the circuit, and is the floor. A WOTS+ or XMSS `owner` is worth
its circuit cost when the same key must also work without a proof (the public path) or must be signed by a device
that does not prove. Then the safe rules are: never sign two messages under one key on the public path; on the
private path, resend rather than re-sign; derive indexes from the note where possible; after a restore, skip ahead.
