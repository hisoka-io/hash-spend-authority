use hsa::Keccak;

// One Keccak-256 of 2208 bytes (hsa::BlackBox): a slice for the per-hash cost.
fn main(x: [u8; 2208]) -> pub [u8; 32] {
    hsa::BlackBox {}.keccak256(x, 2208)
}
