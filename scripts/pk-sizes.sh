#!/usr/bin/env bash
# pk-sizes.sh <prove dir of one circuit, e.g. results/prove/<run>/core-pk>: the raw ProveKit proof size of every
# rep (`prove<r>.log`), one line per rep, sorted by size: "<rep> <bytes>". The hints part of the proof differs between
# runs of the same circuit and profile, so the sizes do too.
set -euo pipefail
d=${1:?usage: pk-sizes.sh <circuit-pk dir>}
for f in "$d"/prove*.log; do
  r=$(basename "$f" .log); r=${r#prove}
  b=$(grep -h 'raw proof bytes' "$f" | sed 's/.*total=\([0-9]*\).*/\1/')
  [ -n "$b" ] || { echo "pk-sizes: no 'raw proof bytes' line in $f" >&2; exit 1; }
  echo "$r $b"
done | sort -k2,2n
