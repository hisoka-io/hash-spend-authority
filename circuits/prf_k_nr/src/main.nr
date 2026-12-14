// PRF authority: owner = keccak256(sk) mod p; Keccak as hsa::PlainNoir.
fn main(value: Field, token: Field, psi: Field, leaf_index: Field, intent: pub Field, sk: Field) -> pub [Field; 2] {
    let _ = intent;
    [hsa::note_leaf(hsa::prf_owner_k(hsa::PlainNoir {}, sk), value, token, psi), hsa::nullifier(psi, leaf_index)]
}
