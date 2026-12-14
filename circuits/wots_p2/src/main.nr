// WOTS+ (w = 16) over Poseidon2: owner = the one-time public key; the signature covers Poseidon2(nullifier, intent).
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, seed: Field, key: Field, sig: [Field; 67]) -> pub [Field; 2] {
    let nf = hsa::nullifier(psi, leaf_index);
    let owner = hsa::wots_p2_recover(seed, key, hsa::message_p2(nf, intent), sig);
    [hsa::note_leaf(owner, value, token, psi), nf]
}
