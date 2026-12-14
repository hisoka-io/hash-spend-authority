#!/usr/bin/env bash
# fetch-deps.sh: fetch the two Noir Keccak libraries at pinned commits into _ext/ (ignored by git) and check every
# source file against scripts/deps.sha256.
#   _ext/keccak256:  noir-lang/keccak256 v0.1.3 (wraps the KECCAKF1600 black box; used for UltraHonk)
#   _ext/provekit:   worldfnd/provekit, only noir-examples/csp-benchmarks/keccak_lib (Keccak-f[1600] in plain Noir;
#                    ProveKit 5ecf4c7 does not lower the black box to R1CS)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
EXT=$ROOT/_ext
mkdir -p "$EXT"
fetch() { # dir url rev [sparse-path]
  local d=$1 url=$2 rev=$3 sparse=${4:-}
  if [ ! -d "$d/.git" ]; then
    git init -q "$d"
    git -C "$d" remote add origin "$url"
  fi
  if [ -n "$sparse" ]; then
    git -C "$d" sparse-checkout set --no-cone "$sparse"
  fi
  git -C "$d" fetch -q --depth 1 --filter=blob:none origin "$rev"
  git -C "$d" -c advice.detachedHead=false checkout -q --detach "$rev"
  echo "$(basename "$d"): $(git -C "$d" rev-parse HEAD)"
}
fetch "$EXT/keccak256" https://github.com/noir-lang/keccak256.git f64ab3af714aa1a1e2699243037e0f11fe5bf706
fetch "$EXT/provekit" https://github.com/worldfnd/provekit.git 5ecf4c7987b35b33e9abd0f807b8e31804bbbc8f \
  /noir-examples/csp-benchmarks/keccak_lib/
(cd "$EXT" && sha256sum -c --quiet "$ROOT/scripts/deps.sha256")
echo "deps ok"
