#!/usr/bin/env bash
# r1cs.sh <out dir> [circuit ...]: ProveKit R1CS counts (`provekit-cli circuit-stats`) on the nargo 1.0.0 artifact of each
# circuit (default: the Poseidon2 circuits and the plain-Noir Keccak circuits that compile under 10 GB). Writes
# <out>/r1cs.tsv (circuit r1cs r1cs_after_opt committed_witnesses_after_opt) and <out>/<circuit>.stats.log.
# PROVEKIT is the provekit-cli that scripts/fetch-prover.sh builds; NARGO defaults to nargo 1.0.0.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?usage: r1cs.sh <out dir> [circuit ...]}
shift
names=("$@")
[ ${#names[@]} -gt 0 ] || names=(core prf_p2 p2step wots_p2 xmss_p2_h10 xmss_p2_h20 prf_k_nr kf32_nr kf64_nr kf96_nr
  kf2208_nr)
NARGO=${NARGO:-$HOME/.nargo-versions/1.0.0/bin/nargo}
PROVEKIT=${PROVEKIT:?set PROVEKIT to the provekit-cli binary from scripts/fetch-prover.sh}
export SKIP_DOTENV=1
mkdir -p "$out"; out=$(cd "$out" && pwd)
{ "$NARGO" --version; sha256sum "$PROVEKIT" | awk '{print "provekit-cli sha256 " $1}'; } > "$out/versions.txt"
printf 'circuit\tr1cs\tr1cs_after_opt\tcommitted_witnesses_after_opt\n' > "$out/r1cs.tsv"
strip() { sed 's/\x1b\[[0-9;]*m//g'; }
for c in "${names[@]}"; do
  (cd "$ROOT/circuits/$c" && "$NARGO" compile --silence-warnings >/dev/null)
  "$PROVEKIT" circuit-stats "$ROOT/circuits/target/$c.json" 2>&1 | strip | sed -e "s|$ROOT|<repo>|g" -e "s|$HOME|~|g" > "$out/$c.stats.log"
  r=$(grep 'TOTAL CONSTRAINTS' "$out/$c.stats.log" | awk '{print $3}')
  a=$(grep -A1 'After Optimization' "$out/$c.stats.log" | grep Constraints | awk '{print $3}')
  w=$(grep -A2 'After Optimization' "$out/$c.stats.log" | grep 'Witnesses:' | awk '{print $3}')
  printf '%s\t%s\t%s\t%s\n' "$c" "$r" "$a" "$w" | tee -a "$out/r1cs.tsv"
done
