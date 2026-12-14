#!/usr/bin/env bash
# gates.sh <out dir> [circuit ...]: UltraHonk gate counts with `bb gates -t evm` on the nargo 1.0.0 artifact of each
# circuit (default: every circuit whose Keccak is the black box). Writes <out>/gates.tsv
# (circuit acir_opcodes circuit_size) and <out>/versions.txt. NARGO and BB default to nargo 1.0.0 and bb 5.3.0 at their
# side-by-side paths.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?usage: gates.sh <out dir> [circuit ...]}
shift
names=("$@")
[ ${#names[@]} -gt 0 ] || names=(core prf_p2 prf_k p2step kf32 kf64 kf96 kf2208 wots_p2 wots_k xmss_p2_h10 xmss_p2_h20
  xmss_k_h10 xmss_k_h20)
NARGO=${NARGO:-$HOME/.nargo-versions/1.0.0/bin/nargo}
BB=${BB:-$HOME/.bb-versions/5.3.0/bb}
export SKIP_DOTENV=1
mkdir -p "$out"; out=$(cd "$out" && pwd)
{ "$NARGO" --version; echo "bb $("$BB" --version)"; } > "$out/versions.txt"
printf 'circuit\tacir_opcodes\tcircuit_size\n' > "$out/gates.tsv"
for c in "${names[@]}"; do
  (cd "$ROOT/circuits/$c" && "$NARGO" compile --silence-warnings >/dev/null)
  "$BB" gates -b "$ROOT/circuits/target/$c.json" -t evm > "$out/$c.gates.json" 2>"$out/$c.gates.err"
  python3 -I -c "
import json,sys
f=json.load(open(sys.argv[1]))['functions'][0]
print('%s\t%d\t%d' % (sys.argv[2], f['acir_opcodes'], f['circuit_size']))" "$out/$c.gates.json" "$c" >> "$out/gates.tsv"
  tail -n 1 "$out/gates.tsv"
done
