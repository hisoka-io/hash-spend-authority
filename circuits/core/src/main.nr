// Note core only: leaf and nullifier, owner a free witness. The floor under every authority row.
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, owner: Field) -> pub [Field; 2] {
    let _ = intent;
    [hsa::note_leaf(owner, value, token, psi), hsa::nullifier(psi, leaf_index)]
}
