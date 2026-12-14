// XMSS of height 10 over Poseidon2: owner = the tree root; the private index selects the one-time key.
global H: u32 = 10;
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, seed: Field, index: Field, sig: [Field; 67], path: [Field; H]) -> pub [Field; 2] {
    let nf = hsa::nullifier(psi, leaf_index);
    let leaf = hsa::wots_p2_recover(seed, index, hsa::message_p2(nf, intent), sig);
    let owner = hsa::xmss_root_p2(leaf, index, path);
    [hsa::note_leaf(owner, value, token, psi), nf]
}
