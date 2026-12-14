#!/usr/bin/env bash
# plant-check.sh: show each check can fail. For every plant: record the file's sha256, apply one edit, run the check
# that guards it and require it to FAIL, restore the file from a copy, require the same sha256, then require the
# check to PASS. Logs go to runs/plants/. Needs what execute.sh and forge need.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$ROOT/runs/plants; mkdir -p "$OUT"
export SKIP_DOTENV=1
ok=0; total=0
run_exec() { bash "$ROOT/scripts/execute.sh" "$@"; }
run_forge() { (cd "$ROOT/sol" && forge test); }
run_negative() { python3 -I "$ROOT/ref/gen.py" "$ROOT/circuits" > /dev/null && bash "$ROOT/scripts/negative.sh"; }
plant() { # id file sed-expr check...
  local id=$1 file=$2 expr=$3; shift 3
  total=$((total + 1))
  local before; before=$(sha256sum "$ROOT/$file" | cut -d' ' -f1)
  cp "$ROOT/$file" "$OUT/$id.orig"
  sed -i "$expr" "$ROOT/$file"
  if cmp -s "$ROOT/$file" "$OUT/$id.orig"; then echo "PLANT $id: edit did not apply"; return; fi
  "$@" > "$OUT/$id.red.log" 2>&1; local red=$?
  cp "$OUT/$id.orig" "$ROOT/$file"
  local after; after=$(sha256sum "$ROOT/$file" | cut -d' ' -f1)
  "$@" > "$OUT/$id.green.log" 2>&1; local green=$?
  if [ $red -ne 0 ] && [ $green -eq 0 ] && [ "$before" = "$after" ]; then
    ok=$((ok + 1)); echo "PLANT $id: caught (red rc $red, restored sha256 ${after:0:12}, green)"
  else
    echo "PLANT $id: NOT CAUGHT (red rc $red, green rc $green, sha256 before ${before:0:12} after ${after:0:12})"
  fi
}
plant noir-chain-select circuits/hsa/src/lib.nr 's/if (j as u8) >= d\[i\] {/if (j as u8) > d[i] {/' run_exec wots_p2
plant noir-k-chain-select circuits/hsa/src/lib.nr 's/if (j as u8) >= d {/if (j as u8) > d {/' run_exec chains1_k
plant noir-checksum circuits/hsa/src/lib.nr 's/out\[66\] = (csum \& 0xf) as u8;/out[66] = ((csum + 1) \& 0xf) as u8;/' run_exec wots_p2
plant noir-xmss-level circuits/hsa/src/lib.nr 's/cur = sponge(TAG_NODE, \[left, right, i as Field\]);/cur = sponge(TAG_NODE, [left, right, 0]);/' run_exec xmss_p2_h10
plant ref-pk-adrs ref/hsa.py 's/^PK_ADRS = 0x0100000000$/PK_ADRS = 0x0200000000/' run_exec wots_k
plant sol-p2-tag sol/src/WotsPoseidon2.sol 's/TAG_CHAIN = 0x6873612d63686e21;/TAG_CHAIN = 0x6873612d63686e22;/' run_forge
plant sol-howl-pkadrs sol/src/WotsKeccak.sol 's/PK_ADRS = 0x0100000000;/PK_ADRS = 0x0100000001;/' run_forge
plant sol-xmss-order sol/src/XmssKeccak.sol 's/keccak256(abi.encodePacked(path\[i\], cur))/keccak256(abi.encodePacked(cur, path[i]))/' run_forge
plant noir-key-range circuits/wots_k/src/main.nr 's/assert(key < 1048576);/assert(key < 18446744073709551615);/' run_negative
echo "plants caught: $ok of $total"
[ $ok -eq $total ]
