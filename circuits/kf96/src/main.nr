use hsa::Keccak;

// One Keccak-256 of 96 bytes (hsa::BlackBox): a slice for the per-hash cost.
fn main(x: [u8; 96]) -> pub [u8; 32] {
    hsa::BlackBox {}.keccak256(x, 96)
}
