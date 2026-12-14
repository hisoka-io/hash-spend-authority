#!/usr/bin/env bash
# execute.sh [circuit ...]: regenerate the Prover.toml files (ref/gen.py), run `nargo execute` on each named circuit
# (default: every circuit whose Keccak is the black box, plus the small plain-Noir slices) and require each circuit
# output to equal what ref/hsa.py computes (circuits/expected.json). Logs go to runs/execute/.
# NARGO defaults to nargo 1.0.0 at its side-by-side path.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
NARGO=${NARGO:-$HOME/.nargo-versions/1.0.0/bin/nargo}
export SKIP_DOTENV=1
python3 -I "$ROOT/ref/gen.py" "$ROOT/circuits"
names=("$@")
[ ${#names[@]} -gt 0 ] || names=(core prf_p2 prf_k prf_k_nr wots_p2 wots_k xmss_p2_h10 xmss_p2_h20 xmss_k_h10 xmss_k_h20
  kf32 kf64 kf96 kf2208 kf32_nr kf64_nr kf96_nr kf2208_nr p2step chains1_k chains4_k chains1_k_nr chains4_k_nr)
OUT=$ROOT/runs/execute; mkdir -p "$OUT"
fail=0
for c in "${names[@]}"; do
  (cd "$ROOT/circuits/$c" && "$NARGO" execute --silence-warnings) > "$OUT/$c.log" 2>&1 || { echo "FAIL $c (nargo, see $OUT/$c.log)"; fail=1; continue; }
  if python3 -I "$ROOT/ref/compare.py" "$ROOT/circuits/expected.json" "$c" "$OUT/$c.log"; then :; else fail=1; fi
done
exit $fail
