#!/usr/bin/env bash
# negative.sh: inputs the circuits must refuse. wots_k bounds the one-time key index below 2^20 so that
# `key << 16 | chain << 8 | step` and `PK_ADRS + key << 40` stay apart (Howl's address layout). With the fixture's
# signature, key = 2^20 - 1 must still execute (control: the range guard is the only thing that differs) and
# key = 2^20 must fail. Needs ref/gen.py to have written circuits/wots_k/Prover.toml (execute.sh does). Logs go to
# runs/negative/. NARGO defaults to nargo 1.0.0 at its side-by-side path.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
NARGO=${NARGO:-$HOME/.nargo-versions/1.0.0/bin/nargo}
export SKIP_DOTENV=1
OUT=$ROOT/runs/negative; mkdir -p "$OUT"
C=$ROOT/circuits/wots_k
trap 'rm -f "$C/KeyMax.toml" "$C/KeyOver.toml"' EXIT
grep -q '^key = ' "$C/Prover.toml" || { echo "negative: no key line in $C/Prover.toml"; exit 1; }
sed 's/^key = .*/key = 1048575/' "$C/Prover.toml" > "$C/KeyMax.toml"
sed 's/^key = .*/key = 1048576/' "$C/Prover.toml" > "$C/KeyOver.toml"
fail=0
if (cd "$C" && "$NARGO" execute --silence-warnings -p KeyMax) > "$OUT/wots_k-key-max.log" 2>&1; then
  echo "OK wots_k key 2^20-1 executes"
else
  echo "FAIL wots_k key 2^20-1 did not execute (see $OUT/wots_k-key-max.log)"; fail=1
fi
if (cd "$C" && "$NARGO" execute --silence-warnings -p KeyOver) > "$OUT/wots_k-key-over.log" 2>&1; then
  echo "FAIL wots_k key 2^20 executed: the key range guard is missing"; fail=1
elif grep -q 'src/main.nr:4:' "$OUT/wots_k-key-over.log" && grep -q 'Cannot satisfy constraint' "$OUT/wots_k-key-over.log"; then
  echo "OK wots_k key 2^20 refused"
else
  echo "FAIL wots_k key 2^20 failed for another reason (see $OUT/wots_k-key-over.log)"; fail=1
fi
exit $fail
