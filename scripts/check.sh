#!/usr/bin/env bash
# check.sh: the quick correctness pass. Python known answers (Keccak-256, Poseidon2), every circuit that compiles
# under 10 GB executed and compared to ref/hsa.py, the wots_k key-range refusal (negative.sh), and the forge tests
# (Howl's WotsKeccak and this repository's Solidity verifiers recover the reference keys; flipped messages are
# refused). Needs scripts/fetch-deps.sh and scripts/fetch-forge-std.sh first. NARGO defaults to nargo 1.0.0 at its
# side-by-side path.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export SKIP_DOTENV=1
(cd "$ROOT/ref" && python3 -B -m unittest discover -p 'test_*.py')
bash "$ROOT/scripts/execute.sh"
bash "$ROOT/scripts/negative.sh"
(cd "$ROOT/sol" && forge test -vv | grep -E 'GAS|PASS|FAIL|Suite result')
echo "check: ok"
