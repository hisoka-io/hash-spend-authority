#!/usr/bin/env bash
# fetch-prover.sh: fetch ProveKit and whir at their pinned commits, apply the patches in patches/ (each checked by
# sha256) and build the patched provekit-cli that r1cs.sh and prove.sh run. Usage: scripts/fetch-prover.sh [ext-dir]
#   ext-dir defaults to ./_ext/prover (ignored by git; kept apart from the sparse ProveKit checkout of fetch-deps.sh).
#   CARGO_TARGET_DIR defaults to <ext-dir>/target. Needs git and a Rust toolchain (cargo).
# Result: <ext-dir>/provekit-cli (a copy of the release binary) and <ext-dir>/provekit-cli.sha256.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
EXT=${1:-$ROOT/_ext/prover}
mkdir -p "$EXT"
EXT=$(cd "$EXT" && pwd)
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$EXT/target}

PK_URL=https://github.com/worldfnd/provekit.git
PK_REV=5ecf4c7987b35b33e9abd0f807b8e31804bbbc8f
WHIR_URL=https://github.com/worldfnd/whir.git
WHIR_REV=d2b16529d0a4fad4f53d088281e9062898d35f5b
PK_PATCH=$ROOT/patches/provekit-5ecf4c7.diff
WHIR_PATCH=$ROOT/patches/whir-d2b1652.diff

(cd "$ROOT/patches" && sha256sum -c --quiet SHA256SUMS)

checkout() { # dir url rev patch
  local d=$1 url=$2 rev=$3 patch=$4
  if [ ! -d "$d/.git" ]; then
    git init -q "$d"
    git -C "$d" remote add origin "$url"
  fi
  if [ "$(git -C "$d" rev-parse -q --verify HEAD 2>/dev/null || true)" != "$rev" ]; then
    git -C "$d" fetch -q --depth 1 origin "$rev"
    git -C "$d" checkout -q --detach "$rev"
  fi
  git -C "$d" reset -q --hard "$rev"
  git -C "$d" clean -q -fdx
  # Zero-context patches (git diff -U0): applied at their exact positions on the pinned commit.
  git -C "$d" apply --unidiff-zero --whitespace=nowarn "$patch"
  echo "$(basename "$d"): $rev + $(basename "$patch")"
}

# The ProveKit patch points its whir dependency at ../whir, so the two checkouts sit side by side.
checkout "$EXT/whir" "$WHIR_URL" "$WHIR_REV" "$WHIR_PATCH"
checkout "$EXT/provekit" "$PK_URL" "$PK_REV" "$PK_PATCH"

(cd "$EXT/provekit" && cargo build --release --locked -p provekit-cli)
cp "$CARGO_TARGET_DIR/release/provekit-cli" "$EXT/provekit-cli"
sha256sum "$EXT/provekit-cli" | tee "$EXT/provekit-cli.sha256"
