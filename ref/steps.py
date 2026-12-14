"""steps.py [samples] [seed]: how many chain steps the EVM verifier walks for one WOTS+ (w = 16) signature.

A verifier walks 15 - d steps on each of the 67 chains. With C the checksum (sum of 15 - d over the 64 message
digits) and its 3 base-16 digits c_j, the total is C + 45 - (c_0 + c_1 + c_2), which grows with C. So:
  exact: computed from the distribution of C for a uniformly random 32-byte digest (64 independent uniform digits),
         giving the bounds (C = 0 and C = 960), the mean and chosen quantiles;
  sample: `samples` digests from random.Random(seed) run through hsa.digits, the same path the fixtures use.
"""
from __future__ import annotations

import os
import random
import sys
from fractions import Fraction

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from hsa import CHAIN_TOP, WOTS_LEN, digits  # noqa: E402

MSG_DIGITS = 64


def steps_of(ds: list[int]) -> int:
    return sum(CHAIN_TOP - d for d in ds)


def steps_from_checksum(c: int) -> int:
    return c + 3 * CHAIN_TOP - sum((c >> s) & 0xF for s in (8, 4, 0))


def checksum_distribution() -> list[int]:
    """Number of 64-digit messages (out of 16^64) per checksum value C."""
    dist = [1]
    for _ in range(MSG_DIGITS):
        nxt = [0] * (len(dist) + CHAIN_TOP)
        for c, n in enumerate(dist):
            for d in range(CHAIN_TOP + 1):
                nxt[c + d] += n
        dist = nxt
    return dist


def main() -> None:
    samples = int(sys.argv[1]) if len(sys.argv) > 1 else 20000
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    assert WOTS_LEN == MSG_DIGITS + 3
    dist = checksum_distribution()
    total = 16**MSG_DIGITS
    assert sum(dist) == total
    by_steps: dict[int, int] = {}
    for c, n in enumerate(dist):
        by_steps[steps_from_checksum(c)] = by_steps.get(steps_from_checksum(c), 0) + n
    mean = Fraction(sum(s * n for s, n in by_steps.items()), total)
    print(f"exact: min {min(by_steps)} max {max(by_steps)} mean {float(mean):.4f}")
    for q in (Fraction(1, 10000), Fraction(1, 100), Fraction(1, 2), Fraction(99, 100), Fraction(9999, 10000)):
        acc = 0
        for s in sorted(by_steps):
            acc += by_steps[s]
            if Fraction(acc, total) >= q:
                print(f"exact: quantile {float(q):g} = {s}")
                break
    rng = random.Random(seed)
    got = []
    for _ in range(samples):
        ds = digits(rng.randbytes(32))
        got.append(steps_of(ds))
        assert got[-1] == steps_from_checksum(sum(CHAIN_TOP - d for d in ds[:MSG_DIGITS]))
    print(f"sample: n {samples} seed {seed} min {min(got)} max {max(got)} mean {sum(got) / samples:.4f}")
    print(f"check: all-zero digest {steps_of(digits(bytes(32)))} steps, all-0xff digest {steps_of(digits(bytes([0xFF] * 32)))} steps")


if __name__ == "__main__":
    main()
