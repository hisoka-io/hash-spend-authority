// The first 1 Keccak WOTS+ chains of a signature (hsa::PlainNoir): a slice for the per-chain cost.
global C: u32 = 1;
fn main(seed: [u8; 32], key: u64, digest: [u8; 32], sig: [[u8; 32]; C]) -> pub [[u8; 32]; C] {
    let d = hsa::digits(digest);
    let mut tops: [[u8; 32]; C] = [[0; 32]; C];
    for i in 0..C {
        tops[i] = hsa::wots_k_chain(hsa::PlainNoir {}, seed, key, i, d[i], sig[i]);
    }
    tops
}
