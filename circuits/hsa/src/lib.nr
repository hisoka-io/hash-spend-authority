// SPDX-License-Identifier: MIT OR Apache-2.0
//! Spend-authority gadgets for a shielded note: a PRF owner key, WOTS+ (w = 16) over Poseidon2 and over Keccak-256,
//! and an XMSS authentication path over either hash. ref/hsa.py is the reference model of every function here.
//! The Keccak WOTS+ is the construction of Howl's WotsKeccak.sol and wots.ts (hisoka-io/darkpool at b17ae056,
//! Apache-2.0); `sponge` is Howl's shared/src/sponge.nr hash.
use std::hash::poseidon2_permutation;

// Two implementations of Keccak-256: the KECCAKF1600 black box (noir-lang/keccak256), which Barretenberg expands
// natively, and Keccak-f[1600] in plain Noir (ProveKit's csp-benchmarks keccak_lib), which an R1CS backend compiles.
pub trait Keccak {
    fn keccak256<let N: u32>(self, input: [u8; N], message_size: u32) -> [u8; 32];
}

pub struct BlackBox {}
pub struct PlainNoir {}

impl Keccak for BlackBox {
    fn keccak256<let N: u32>(self, input: [u8; N], message_size: u32) -> [u8; 32] {
        keccak256::keccak256(input, message_size)
    }
}

impl Keccak for PlainNoir {
    fn keccak256<let N: u32>(self, input: [u8; N], message_size: u32) -> [u8; 32] {
        csp_keccak_lib::keccak256(input, message_size)
    }
}

pub global TWO_POW_64: Field = 18446744073709551616;
global RATE: u32 = 3;

pub global TAG_LEAF: Field = 0x450c025ae6a1c343;
pub global TAG_NF: Field = 0xf70de79c250c01e8;
pub global TAG_OWNER: Field = 0x6873612d6f776e72;
pub global TAG_MSG: Field = 0x6873612d6d736721;
pub global TAG_CHAIN: Field = 0x6873612d63686e21;
pub global TAG_PK: Field = 0x6873612d776f7473;
pub global TAG_NODE: Field = 0x6873612d6e6f6465;

pub global WOTS_LEN: u32 = 67;
global CHAIN_TOP: u32 = 15;
global PK_ADRS: u64 = 0x0100000000;

// Poseidon2 (t = 4, rate 3) sponge with IV = len * 2^64 + tag.
pub fn sponge<let N: u32>(tag: Field, input: [Field; N]) -> Field {
    let mut state: [Field; 4] = [0, 0, 0, (N as Field) * TWO_POW_64 + tag];
    for chunk in 0..(N / RATE) {
        for i in 0..RATE {
            state[i] += input[chunk * RATE + i];
        }
        state = poseidon2_permutation(state);
    }
    let rem = N % RATE;
    if (N == 0) | (rem != 0) {
        for j in 0..RATE {
            if j < rem {
                state[j] += input[(N / RATE) * RATE + j];
            }
        }
        state = poseidon2_permutation(state);
    }
    state[0]
}

pub fn be32(x: Field) -> [u8; 32] {
    x.to_be_bytes()
}

// Big-endian bytes reduced mod the field modulus, as Howl's recoveryKeyOfRoot reduces a Keccak root.
pub fn to_field(b: [u8; 32]) -> Field {
    let mut acc: Field = 0;
    for i in 0..32 {
        acc = acc * 256 + b[i] as Field;
    }
    acc
}

// The 67 base-16 digits FIPS 205 signs: 64 message nibbles (big-endian), then 3 checksum nibbles.
pub fn digits(msg: [u8; 32]) -> [u8; 67] {
    let mut out: [u8; 67] = [0; 67];
    let mut csum: u32 = 0;
    for i in 0..32 {
        let hi = msg[i] >> 4;
        let lo = msg[i] & 0xf;
        out[2 * i] = hi;
        out[2 * i + 1] = lo;
        csum += (30 - hi - lo) as u32;
    }
    out[64] = ((csum >> 8) & 0xf) as u8;
    out[65] = ((csum >> 4) & 0xf) as u8;
    out[66] = (csum & 0xf) as u8;
    out
}

pub fn note_leaf(owner: Field, value: Field, token: Field, psi: Field) -> Field {
    sponge(TAG_LEAF, [owner, value, token, psi])
}

pub fn nullifier(psi: Field, leaf_index: Field) -> Field {
    sponge(TAG_NF, [psi, leaf_index])
}

pub fn prf_owner_p2(sk: Field) -> Field {
    sponge(TAG_OWNER, [sk])
}

pub fn prf_owner_k<K: Keccak>(k: K, sk: Field) -> Field {
    to_field(k.keccak256(be32(sk), 32))
}

pub fn message_p2(nf: Field, intent: Field) -> Field {
    sponge(TAG_MSG, [nf, intent])
}

pub fn message_k<K: Keccak>(k: K, nf: Field, intent: Field) -> [u8; 32] {
    let mut buf: [u8; 64] = [0; 64];
    let a = be32(nf);
    let b = be32(intent);
    for i in 0..32 {
        buf[i] = a[i];
        buf[32 + i] = b[i];
    }
    k.keccak256(buf, 64)
}

// The WOTS+ public key a Poseidon2 signature over `msg` recovers. Each chain takes all 15 steps and keeps the ones at
// or above its digit, since the digit is a witness.
pub fn wots_p2_recover(seed: Field, key: Field, msg: Field, sig: [Field; 67]) -> Field {
    let d = digits(be32(msg));
    let mut tops: [Field; 69] = [0; 69];
    tops[0] = seed;
    tops[1] = PK_ADRS as Field + key * 1099511627776;
    for i in 0..WOTS_LEN {
        let mut x = sig[i];
        for j in 0..CHAIN_TOP {
            let adrs = key * 65536 + ((i * 256 + j) as Field);
            let y = sponge(TAG_CHAIN, [seed, adrs, x]);
            if (j as u8) >= d[i] {
                x = y;
            }
        }
        tops[2 + i] = x;
    }
    sponge(TAG_PK, tops)
}

fn put_u64<let N: u32>(buf: &mut [u8; N], slot: u32, v: u64) {
    for b in 0..8 {
        buf[slot * 32 + 24 + b] = ((v >> (56 - 8 * b as u64)) & 0xff) as u8;
    }
}

// One Keccak WOTS+ chain from position d to the top, all 15 steps taken and the ones at or above d kept.
pub fn wots_k_chain<K: Keccak>(k: K, seed: [u8; 32], key: u64, i: u32, d: u8, sig_i: [u8; 32]) -> [u8; 32] {
    let mut x = sig_i;
    for j in 0..CHAIN_TOP {
        let mut buf: [u8; 96] = [0; 96];
        for b in 0..32 {
            buf[b] = seed[b];
            buf[64 + b] = x[b];
        }
        put_u64(&mut buf, 1, (key << 16) | ((i * 256 + j) as u64));
        let y = k.keccak256(buf, 96);
        if (j as u8) >= d {
            x = y;
        }
    }
    x
}

// The Keccak WOTS+ public key of Howl's WotsKeccak.publicKey, for a key index below 2^20.
pub fn wots_k_recover<K: Keccak>(k: K, seed: [u8; 32], key: u64, digest: [u8; 32], sig: [[u8; 32]; 67]) -> [u8; 32] {
    let d = digits(digest);
    let mut pk_in: [u8; 2208] = [0; 2208];
    for b in 0..32 {
        pk_in[b] = seed[b];
    }
    put_u64(&mut pk_in, 1, PK_ADRS | (key << 40));
    for i in 0..WOTS_LEN {
        let x = wots_k_chain(k, seed, key, i, d[i], sig[i]);
        for b in 0..32 {
            pk_in[(2 + i) * 32 + b] = x[b];
        }
    }
    k.keccak256(pk_in, 2208)
}

// XMSS authentication path, Poseidon2 nodes with the level as third input. The index is private and below 2^H.
pub fn xmss_root_p2<let H: u32>(leaf: Field, index: Field, path: [Field; H]) -> Field {
    let bits: [bool; H] = index.to_le_bits();
    let mut cur = leaf;
    for i in 0..H {
        let b = bits[i] as Field;
        let left = cur + b * (path[i] - cur);
        let right = cur + path[i] - left;
        cur = sponge(TAG_NODE, [left, right, i as Field]);
    }
    cur
}

// XMSS authentication path, Keccak nodes keccak256(left || right) as Howl's wotsKeyRoot folds its keys.
pub fn xmss_root_k<K: Keccak, let H: u32>(k: K, leaf: [u8; 32], index: Field, path: [[u8; 32]; H]) -> [u8; 32] {
    let bits: [bool; H] = index.to_le_bits();
    let mut cur = leaf;
    for i in 0..H {
        let mut buf: [u8; 64] = [0; 64];
        for b in 0..32 {
            if bits[i] {
                buf[b] = path[i][b];
                buf[32 + b] = cur[b];
            } else {
                buf[b] = cur[b];
                buf[32 + b] = path[i][b];
            }
        }
        cur = k.keccak256(buf, 64);
    }
    cur
}

#[test]
fn digits_of_zero_and_max() {
    let z = digits([0; 32]);
    assert(z[63] == 0);
    // csum = 64 * 15 = 960 = 0x3c0
    assert((z[64] == 3) & (z[65] == 12) & (z[66] == 0));
    let m = digits([0xff; 32]);
    assert((m[0] == 15) & (m[64] == 0) & (m[65] == 0) & (m[66] == 0));
}
