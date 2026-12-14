"""Reference model of the spend-authority statements in circuits/: the note core, the PRF authority, WOTS+ (w = 16)
over Poseidon2 and over Keccak-256, and an XMSS authentication path over either hash.

The Keccak WOTS+ follows Howl's packages/wallets/src/keys/wots.ts and WotsKeccak.sol (hisoka-io/darkpool at
b17ae056, Apache-2.0) word for word: n = 32 bytes, len1 = 64, len2 = 3, F(seed, adrs, x) = keccak256(seed || adrs ||
x) with adrs = key * 2^16 + chain * 2^8 + step, T_len = keccak256(seed || PK_ADRS + key * 2^40 || tops), chain
secrets keccak256(skSeed || pubSeed || key || chain), every word a 32-byte big-endian slot. The Poseidon2 WOTS+ keeps
the same chain, digit and checksum layout with one field element per word and Howl's Poseidon2 sponge as the hash.
"""
from __future__ import annotations

from keccak import keccak256
from poseidon2 import P, permutation

TWO_POW_64 = 1 << 64
RATE = 3

# Domain tags (field elements). TAG_LEAF and TAG_NF are the values of Howl's shared/src/tags.nr; the rest are this
# repository's own.
TAG_LEAF = 0x450C025AE6A1C343
TAG_NF = 0xF70DE79C250C01E8
TAG_OWNER = 0x6873612D6F776E72  # "hsa-ownr"
TAG_MSG = 0x6873612D6D736721  # "hsa-msg!"
TAG_CHAIN = 0x6873612D63686E21  # "hsa-chn!"
TAG_PK = 0x6873612D776F7473  # "hsa-wots"
TAG_SK = 0x6873612D736B2121  # "hsa-sk!!"
TAG_NODE = 0x6873612D6E6F6465  # "hsa-node"

WOTS_LEN = 67
CHAIN_TOP = 15
PK_ADRS = 0x0100000000


def sponge(tag: int, inputs: list[int]) -> int:
    """Howl's shared/src/sponge.nr hash: Poseidon2 t = 4, rate 3, IV = len * 2^64 + tag."""
    n = len(inputs)
    state = [0, 0, 0, (n * TWO_POW_64 + tag) % P]
    full = n // RATE
    for c in range(full):
        for i in range(RATE):
            state[i] = (state[i] + inputs[c * RATE + i]) % P
        state = permutation(state)
    rem = n % RATE
    if n == 0 or rem != 0:
        for j in range(rem):
            state[j] = (state[j] + inputs[full * RATE + j]) % P
        state = permutation(state)
    return state[0]


def be32(x: int) -> bytes:
    return x.to_bytes(32, "big")


def digits(msg: bytes) -> list[int]:
    """The 67 base-16 digits FIPS 205 signs: 64 message nibbles, then 3 checksum nibbles."""
    assert len(msg) == 32
    out = []
    csum = 0
    for b in msg:
        for d in (b >> 4, b & 0xF):
            out.append(d)
            csum += CHAIN_TOP - d
    csum <<= 4
    out += [(csum >> (12 - 4 * i)) & 0xF for i in range(3)]
    return out


# ---- Keccak WOTS+ (Howl's construction) ----

def k_adrs(key: int, chain: int, step: int) -> int:
    return (key << 16) | (chain << 8) | step


def k_chain_start(sk_seed: int, pub_seed: int, key: int, chain: int) -> bytes:
    return keccak256(be32(sk_seed) + be32(pub_seed) + be32(key) + be32(chain))


def k_walk(pub_seed: int, key: int, chain: int, x: bytes, frm: int, to: int) -> bytes:
    for step in range(frm, to):
        x = keccak256(be32(pub_seed) + be32(k_adrs(key, chain, step)) + x)
    return x


def k_compress(pub_seed: int, key: int, tops: list[bytes]) -> bytes:
    return keccak256(be32(pub_seed) + be32(PK_ADRS | (key << 40)) + b"".join(tops))


def k_public_key(sk_seed: int, pub_seed: int, key: int) -> bytes:
    tops = [k_walk(pub_seed, key, i, k_chain_start(sk_seed, pub_seed, key, i), 0, CHAIN_TOP) for i in range(WOTS_LEN)]
    return k_compress(pub_seed, key, tops)


def k_sign(sk_seed: int, pub_seed: int, key: int, digest: bytes) -> list[bytes]:
    return [k_walk(pub_seed, key, i, k_chain_start(sk_seed, pub_seed, key, i), 0, d)
            for i, d in enumerate(digits(digest))]


def k_recover(pub_seed: int, key: int, digest: bytes, sig: list[bytes]) -> bytes:
    tops = [k_walk(pub_seed, key, i, s, d, CHAIN_TOP) for i, (d, s) in enumerate(zip(digits(digest), sig))]
    return k_compress(pub_seed, key, tops)


def k_pair(a: bytes, b: bytes) -> bytes:
    """Howl's wotsKeyRoot node: keccak256(left || right)."""
    return keccak256(a + b)


# ---- Poseidon2 WOTS+ ----

def p_chain_start(sk_seed: int, key: int, chain: int) -> int:
    return sponge(TAG_SK, [sk_seed, key, chain])


def p_step(pub_seed: int, key: int, chain: int, step: int, x: int) -> int:
    return sponge(TAG_CHAIN, [pub_seed, (key << 16) | (chain << 8) | step, x])


def p_walk(pub_seed: int, key: int, chain: int, x: int, frm: int, to: int) -> int:
    for step in range(frm, to):
        x = p_step(pub_seed, key, chain, step, x)
    return x


def p_compress(pub_seed: int, key: int, tops: list[int]) -> int:
    return sponge(TAG_PK, [pub_seed, PK_ADRS | (key << 40)] + tops)


def p_public_key(sk_seed: int, pub_seed: int, key: int) -> int:
    tops = [p_walk(pub_seed, key, i, p_chain_start(sk_seed, key, i), 0, CHAIN_TOP) for i in range(WOTS_LEN)]
    return p_compress(pub_seed, key, tops)


def p_sign(sk_seed: int, pub_seed: int, key: int, msg: int) -> list[int]:
    return [p_walk(pub_seed, key, i, p_chain_start(sk_seed, key, i), 0, d) for i, d in enumerate(digits(be32(msg)))]


def p_recover(pub_seed: int, key: int, msg: int, sig: list[int]) -> int:
    tops = [p_walk(pub_seed, key, i, s, d, CHAIN_TOP) for i, (d, s) in enumerate(zip(digits(be32(msg)), sig))]
    return p_compress(pub_seed, key, tops)


def p_node(left: int, right: int, level: int) -> int:
    return sponge(TAG_NODE, [left, right, level])


# ---- the note core shared by every row ----

def note_leaf(owner: int, value: int, token: int, psi: int) -> int:
    return sponge(TAG_LEAF, [owner, value, token, psi])


def nullifier(psi: int, leaf_index: int) -> int:
    return sponge(TAG_NF, [psi, leaf_index])


def p_message(nf: int, intent: int) -> int:
    return sponge(TAG_MSG, [nf, intent])


def k_message(nf: int, intent: int) -> bytes:
    return keccak256(be32(nf) + be32(intent))


def to_field(b: bytes) -> int:
    return int.from_bytes(b, "big") % P


def xmss_root_p2(leaf: int, index: int, path: list[int]) -> int:
    cur = leaf
    for level, sib in enumerate(path):
        left, right = (sib, cur) if (index >> level) & 1 else (cur, sib)
        cur = p_node(left, right, level)
    return cur


def xmss_root_k(leaf: bytes, index: int, path: list[bytes]) -> bytes:
    cur = leaf
    for level, sib in enumerate(path):
        cur = k_pair(sib, cur) if (index >> level) & 1 else k_pair(cur, sib)
    return cur
