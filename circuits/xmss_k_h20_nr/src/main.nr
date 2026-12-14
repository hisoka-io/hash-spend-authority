// XMSS of height 20 over Keccak-256 (Howl's WOTS+ leaves, keccak256(left || right) nodes): owner = the root mod p.
// Keccak as hsa::PlainNoir.
global H: u32 = 20;
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, seed: [u8; 32], index: Field, sig: [[u8; 32]; 67], path: [[u8; 32]; H]) -> pub [Field; 2] {
    let nf = hsa::nullifier(psi, leaf_index);
    let k = hsa::PlainNoir {};
    let leaf = hsa::wots_k_recover(k, seed, index as u64, hsa::message_k(k, nf, intent), sig);
    let owner = hsa::to_field(hsa::xmss_root_k(k, leaf, index, path));
    [hsa::note_leaf(owner, value, token, psi), nf]
}
