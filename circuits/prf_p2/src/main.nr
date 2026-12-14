// PRF authority: owner = Poseidon2(sk); the proof shows knowledge of sk.
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, sk: Field) -> pub [Field; 2] {
    let _ = intent;
    [hsa::note_leaf(hsa::prf_owner_p2(sk), value, token, psi), hsa::nullifier(psi, leaf_index)]
}
