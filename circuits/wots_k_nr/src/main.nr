// WOTS+ (w = 16) over Keccak-256, Howl's WotsKeccak construction: owner = the public key mod p; the signature covers
// keccak256(nullifier || intent). Keccak as hsa::PlainNoir.
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, seed: [u8; 32], key: u64, sig: [[u8; 32]; 67]) -> pub [Field; 2] {
    assert(key < 1048576);
    let nf = hsa::nullifier(psi, leaf_index);
    let k = hsa::PlainNoir {};
    let owner = hsa::to_field(hsa::wots_k_recover(k, seed, key, hsa::message_k(k, nf, intent), sig));
    [hsa::note_leaf(owner, value, token, psi), nf]
}
