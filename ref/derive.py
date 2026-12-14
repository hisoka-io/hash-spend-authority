"""derive.py <gates.tsv ...> -- <r1cs.tsv ...>: the DERIVED rows of RESULTS.md, from measured counts only.

The plain-Noir Keccak WOTS+ and XMSS circuits do not compile under the 10 GB per-job cap (results/r1cs/*-wots_k_nr/
CAP-HIT.md), so their R1CS counts are put together from slices that do compile:
  O    fixed cost of the first Keccak call in a circuit (tables, setup) = kf32 - m
  m    one extra Keccak-f[1600] block                                = (kf2208 - kf32) / 16   (17 blocks vs 1)
  s    one extra WOTS+ chain (15 steps, digit select)                = (chains4 - chains1) / 3
  WOTS = chains1 + 66 s + (kf2208 - O) + (kf64 - O) + core           (67 chains, T_len, message hash, note core)
The same formula is applied to the UltraHonk gate counts, where the full circuit is also measured, and the relative
error there is printed as the formula's calibration.
XMSS adds one Keccak node per level: per level = (xmss_k_h20 - xmss_k_h10) / 10 where measured (UltraHonk), and
(kf64 - O) as a lower bound on the per-level cost where not (R1CS). The R1CS XMSS totals add that to the WOTS+
estimate, so they are estimates too, not strict bounds.
"""
from __future__ import annotations

import sys


def load(paths: list[str], col: str) -> dict[str, int]:
    out: dict[str, int] = {}
    for p in paths:
        lines = open(p).read().strip().splitlines()
        head = lines[0].split("\t")
        i = head.index(col)
        for ln in lines[1:]:
            f = ln.split("\t")
            out[f[0].removesuffix("_nr")] = int(f[i])
    return out


def wots(c: dict[str, int]) -> tuple[float, dict[str, float]]:
    m = (c["kf2208"] - c["kf32"]) / 16
    o = c["kf32"] - m
    s = (c["chains4_k"] - c["chains1_k"]) / 3
    total = c["chains1_k"] + 66 * s + (c["kf2208"] - o) + (c["kf64"] - o) + c["core"]
    return total, {"m": m, "O": o, "s": s}


def main() -> None:
    args = sys.argv[1:]
    sep = args.index("--")
    gates = load(args[:sep], "circuit_size")
    r1cs = load(args[sep + 1:], "r1cs")
    r1cs_opt = load(args[sep + 1:], "r1cs_after_opt")

    pg, kg = wots(gates)
    err = (pg - gates["wots_k"]) / gates["wots_k"]
    lvl_g = (gates["xmss_k_h20"] - gates["xmss_k_h10"]) / 10
    print("UltraHonk gates (bb 5.3.0)")
    print(f"  per Keccak-f block m = {kg['m']:,.1f}; first-call overhead O = {kg['O']:,.1f}; per chain s = {kg['s']:,.1f}")
    print(f"  WOTS+ Keccak predicted {pg:,.0f} vs measured {gates['wots_k']:,} ({err:+.3%}) [calibration]")
    print(f"  XMSS Keccak per level (measured slope h10->h20) = {lvl_g:,.1f}; lower bound kf64 - O = {gates['kf64'] - kg['O']:,.1f}")
    print(f"  XMSS Poseidon2 per level = {(gates['xmss_p2_h20'] - gates['xmss_p2_h10']) / 10:,.1f}")
    print(f"  WOTS+ Poseidon2 authority over the note core = {gates['wots_p2'] - gates['core']:,}; PRF = {gates['prf_p2'] - gates['core']:,}")

    for name, c in (("R1CS before ProveKit optimisation", r1cs), ("R1CS after ProveKit optimisation", r1cs_opt)):
        pr, kr = wots(c)
        lvl = c["kf64"] - kr["O"]
        print(name)
        print(f"  per Keccak-f block m = {kr['m']:,.1f}; first-call overhead O = {kr['O']:,.1f}; per chain s = {kr['s']:,.1f}")
        print(f"  WOTS+ Keccak (plain Noir) DERIVED {pr:,.0f}")
        print(f"  XMSS Keccak per level lower bound {lvl:,.1f}; h10 about {pr + 10 * lvl:,.0f}; h20 about {pr + 20 * lvl:,.0f}")
        print(f"  XMSS Poseidon2 per level = {(c['xmss_p2_h20'] - c['xmss_p2_h10']) / 10:,.1f}")
        print(f"  WOTS+ Poseidon2 authority over the note core = {c['wots_p2'] - c['core']:,}; PRF = {c['prf_p2'] - c['core']:,}")


if __name__ == "__main__":
    main()
