// One WOTS+ chain step over Poseidon2: a slice for the per-hash cost.
fn main(seed: Field, adrs: Field, x: Field) -> pub Field {
    hsa::sponge(hsa::TAG_CHAIN, [seed, adrs, x])
}
