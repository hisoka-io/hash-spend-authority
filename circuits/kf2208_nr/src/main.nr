use hsa::Keccak;

// One Keccak-256 of 2208 bytes (hsa::PlainNoir): a slice for the per-hash cost.
fn main(x: [u8; 2208]) -> pub [u8; 32] {
    hsa::PlainNoir {}.keccak256(x, 2208)
}
