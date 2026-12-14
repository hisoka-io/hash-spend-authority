#!/usr/bin/env bash
# prove.sh <uh|pk> <out dir> <reps> <circuit ...>: prove each circuit `reps` times and verify once.
#   uh: UltraHonk with bb 5.3.0 (ZK, EVM transcript, `bb prove -t evm --write_vk`), proof size = the proof file.
#   pk: ProveKit (Spartan + WHIR, ZK witness, Keccak transcript) with the provekit-cli of scripts/fetch-prover.sh and the
#       profile set below; proof size = raw proof bytes before zstd,
#       min/max over the reps (the hints part of a ProveKit proof varies from run to run).
# Records min/median/max wall seconds and peak RSS (GNU time) in <out>/summary.tsv. Run under a memory cap.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
mode=${1:?uh|pk}; out=${2:?out dir}; reps=${3:?reps}; shift 3
NARGO=${NARGO:-$HOME/.nargo-versions/1.0.0/bin/nargo}
BB=${BB:-$HOME/.bb-versions/5.3.0/bb}
export SKIP_DOTENV=1
export PK_SEC=100 PK_RATE=8 PK_FOLD0=4 PK_FOLD=4 PK_POW=28 PK_DIGEST_BYTES=25 PK_DEDUP=1 PK_ELIDE=1
unset PK_RELAYOUT PK_RELAYOUT_ATTACH PK_RELAYOUT_T2
mkdir -p "$out"; out=$(cd "$out" && pwd)
strip() { sed 's/\x1b\[[0-9;]*m//g' | sed -e "s|$ROOT|<repo>|g" -e "s|$HOME|~|g"; }
python3 -I "$ROOT/ref/gen.py" "$ROOT/circuits" > /dev/null
{ "$NARGO" --version; [ "$mode" = uh ] && echo "bb $("$BB" --version)"; [ "$mode" = pk ] && sha256sum "$PROVEKIT" | awk '{print "provekit-cli sha256 " $1}' && env | grep '^PK_' | sort; } > "$out/versions.txt" || true
[ -f "$out/summary.tsv" ] || printf 'circuit\tbackend\tprove_s_min_med_max\tprove_rss_kb\tproof_bytes\tverify\n' > "$out/summary.tsv"
cd "$ROOT/circuits"
for c in "$@"; do
  D=$out/$c-$mode; rm -rf "$D"; mkdir -p "$D"
  (cd "$c" && "$NARGO" execute --silence-warnings) 2>&1 | strip > "$D/execute.log"
  if [ "$mode" = uh ]; then
    for r in $(seq 1 "$reps"); do
      /usr/bin/time -v "$BB" prove -b "target/$c.json" -w "target/$c.gz" -t evm --write_vk -o "$D/p$r" 2>&1 | strip > "$D/prove$r.log"
    done
    "$BB" verify -k "$D/p1/vk" -p "$D/p1/proof" -i "$D/p1/public_inputs" -t evm 2>&1 | strip > "$D/verify.log"; [ "${PIPESTATUS[0]}" -eq 0 ] && v=ok || v=FAIL
    size=$(stat -c %s "$D/p1/proof")
    rm -rf "$D"/p[2-9]
  else
    (cd "$c" && /usr/bin/time -v "$PROVEKIT" prepare . --hash keccak --witness-mode zk -p "$D/$c.pkp" -v "$D/$c.pkv") 2>&1 | strip > "$D/prepare.log"
    for r in $(seq 1 "$reps"); do
      /usr/bin/time -v "$PROVEKIT" prove -p "$D/$c.pkp" -i "$c/Prover.toml" -o "$D/$c.$r.np" 2>&1 | strip > "$D/prove$r.log"
    done
    "$PROVEKIT" verify -v "$D/$c.pkv" --proof "$D/$c.1.np" 2>&1 | strip > "$D/verify.log"; [ "${PIPESTATUS[0]}" -eq 0 ] && v=ok || v=FAIL
    size=$(bash "$ROOT/scripts/pk-sizes.sh" "$D" | awk 'NR == 1 {lo = $2} {hi = $2} END {print (lo == hi) ? lo : lo "/" hi}')
    rm -f "$D"/*.pkp "$D"/*.np "$D"/*.pkv
  fi
  secs=$(for r in $(seq 1 "$reps"); do grep 'Elapsed (wall' "$D/prove$r.log" | awk '{print $NF}'; done | python3 -I "$ROOT/ref/wall.py")
  rss=$(grep -h 'Maximum resident' "$D"/prove*.log | awk '{print $NF}' | sort -n | tail -1)
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$c" "$mode" "$secs" "$rss" "$size" "$v" | tee -a "$out/summary.tsv"
done
