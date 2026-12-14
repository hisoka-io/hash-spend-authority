use hsa::Keccak;

// One Keccak-256 of 96 bytes (hsa::PlainNoir): a slice for the per-hash cost.
fn main(x: [u8; 96]) -> pub [u8; 32] {
    hsa::PlainNoir {}.keccak256(x, 96)
}
