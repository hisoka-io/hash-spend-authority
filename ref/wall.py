"""Read GNU time wall clocks (m:ss.cc or h:mm:ss) on stdin; print min/median/max seconds."""
import statistics
import sys

vals = []
for line in sys.stdin:
    parts = [float(p) for p in line.strip().split(":")]
    s = 0.0
    for p in parts:
        s = s * 60 + p
    vals.append(s)
print(f"{min(vals):.2f}/{statistics.median(vals):.2f}/{max(vals):.2f}")
