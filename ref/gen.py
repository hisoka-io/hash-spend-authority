"""Write a Prover.toml for every circuit in circuits/ and the outputs ref/hsa.py expects (circuits/expected.json).

Fixed inputs, so every run writes the same files. XMSS siblings are hashes of their position: a path through a tree
whose other one-time keys are never generated. The statement and its cost are the same as for a fully generated
tree, since the circuit sees only the path.
Usage: python3 -I ref/gen.py <circuits dir>
"""
from __future__ import annotations

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import hsa  # noqa: E402
from keccak import keccak256  # noqa: E402

VALUE = 1000
TOKEN = 0xDEAD
PSI = 0x1F2E3D4C5B6A79881F2E3D4C5B6A79881F2E3D4C5B6A79881F2E3D4C5B6A
LEAF_INDEX = 5
INTENT = 0x0A11CE0B0B
SK = 0x2C0FFEE15600DD
SK_SEED = 0x5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED5EED
PUB_SEED = 0x0B5EED0B5EED0B5EED0B5EED0B5EED0B5EED0B5EED0B5EED0B5EED0B5EED
WOTS_KEY = 2
XMSS_INDEX = {10: 0x2B5, 20: 0x9A3C5}


def f(x: int) -> str:
    return f'"0x{x:064x}"'


def u8s(b: bytes) -> str:
    return "[" + ", ".join(str(x) for x in b) + "]"


def u8ss(bs: list[bytes]) -> str:
    return "[" + ", ".join(u8s(b) for b in bs) + "]"


def fs(xs: list[int]) -> str:
    return "[" + ", ".join(f(x) for x in xs) + "]"


def hexed(o: object) -> object:
    """Every integer as a 32-byte 0x word, the form forge's parseJsonBytes32 reads."""
    if isinstance(o, dict):
        return {k: hexed(v) for k, v in o.items()}
    if isinstance(o, list):
        return [hexed(v) for v in o]
    if isinstance(o, int):
        return f"0x{o:064x}"
    return o


def common() -> list[str]:
    return [f"value = {f(VALUE)}", f"token = {f(TOKEN)}", f"psi = {f(PSI)}", f"leaf_index = {f(LEAF_INDEX)}",
            f"intent = {f(INTENT)}"]


def main() -> None:
    root = sys.argv[1]
    nf = hsa.nullifier(PSI, LEAF_INDEX)
    files: dict[str, list[str]] = {}
    expected: dict[str, list[int]] = {}

    def note(name: str, owner: int, extra: list[str]) -> None:
        files[name] = common() + extra
        expected[name] = [hsa.note_leaf(owner, VALUE, TOKEN, PSI), nf]

    note("core", 0x0123456789, [f"owner = {f(0x0123456789)}"])
    note("prf_p2", hsa.sponge(hsa.TAG_OWNER, [SK]), [f"sk = {f(SK)}"])
    for n in ("prf_k", "prf_k_nr"):
        note(n, hsa.to_field(keccak256(hsa.be32(SK))), [f"sk = {f(SK)}"])

    pmsg = hsa.p_message(nf, INTENT)
    psig = hsa.p_sign(SK_SEED, PUB_SEED, WOTS_KEY, pmsg)
    ppk = hsa.p_public_key(SK_SEED, PUB_SEED, WOTS_KEY)
    assert hsa.p_recover(PUB_SEED, WOTS_KEY, pmsg, psig) == ppk
    note("wots_p2", ppk, [f"seed = {f(PUB_SEED)}", f"key = {f(WOTS_KEY)}", f"sig = {fs(psig)}"])

    kmsg = hsa.k_message(nf, INTENT)
    ksig = hsa.k_sign(SK_SEED, PUB_SEED, WOTS_KEY, kmsg)
    kpk = hsa.k_public_key(SK_SEED, PUB_SEED, WOTS_KEY)
    assert hsa.k_recover(PUB_SEED, WOTS_KEY, kmsg, ksig) == kpk
    for n in ("wots_k", "wots_k_nr"):
        note(n, hsa.to_field(kpk), [f"seed = {u8s(hsa.be32(PUB_SEED))}", f"key = {WOTS_KEY}", f"sig = {u8ss(ksig)}"])

    sol: dict[str, object] = {
        "k": {"seed": PUB_SEED, "key": WOTS_KEY, "digest": "0x" + kmsg.hex(), "sig": ["0x" + x.hex() for x in ksig],
              "pk": "0x" + kpk.hex()},
        "p": {"seed": PUB_SEED, "key": WOTS_KEY, "msg": pmsg, "sig": psig, "pk": ppk},
    }
    for h, idx in XMSS_INDEX.items():
        sig = hsa.p_sign(SK_SEED, PUB_SEED, idx, pmsg)
        leaf = hsa.p_public_key(SK_SEED, PUB_SEED, idx)
        assert hsa.p_recover(PUB_SEED, idx, pmsg, sig) == leaf
        path = [hsa.sponge(hsa.TAG_NODE, [h, lvl]) for lvl in range(h)]
        note(f"xmss_p2_h{h}", hsa.xmss_root_p2(leaf, idx, path),
             [f"seed = {f(PUB_SEED)}", f"index = {f(idx)}", f"sig = {fs(sig)}",
              f"path = {fs(path)}"])
        ksig_i = hsa.k_sign(SK_SEED, PUB_SEED, idx, kmsg)
        kleaf = hsa.k_public_key(SK_SEED, PUB_SEED, idx)
        assert hsa.k_recover(PUB_SEED, idx, kmsg, ksig_i) == kleaf
        kpath = [keccak256(hsa.be32(h) + hsa.be32(lvl)) for lvl in range(h)]
        sol[f"p{h}"] = {"index": idx, "sig": sig, "path": path, "root": hsa.xmss_root_p2(leaf, idx, path)}
        sol[f"k{h}"] = {"index": idx, "sig": ["0x" + x.hex() for x in ksig_i], "path": ["0x" + x.hex() for x in kpath],
                        "root": "0x" + hsa.xmss_root_k(kleaf, idx, kpath).hex()}
        for n in (f"xmss_k_h{h}", f"xmss_k_h{h}_nr"):
            note(n, hsa.to_field(hsa.xmss_root_k(kleaf, idx, kpath)),
                 [f"seed = {u8s(hsa.be32(PUB_SEED))}", f"index = {f(idx)}", f"sig = {u8ss(ksig_i)}",
                  f"path = {u8ss(kpath)}"])

    out: dict[str, object] = {"note": expected}
    kd = hsa.digits(kmsg)
    for c in (1, 4):
        for s in ("", "_nr"):
            files[f"chains{c}_k{s}"] = [f"seed = {u8s(hsa.be32(PUB_SEED))}", f"key = {WOTS_KEY}", f"digest = {u8s(kmsg)}",
                                         f"sig = {u8ss(ksig[:c])}"]
        out[f"chains{c}_k"] = [b for i in range(c) for b in hsa.k_walk(PUB_SEED, WOTS_KEY, i, ksig[i], kd[i], hsa.CHAIN_TOP)]
    for n in (32, 64, 96, 2208):
        x = bytes((7 * i + n) & 0xFF for i in range(n))
        for s in ("", "_nr"):
            files[f"kf{n}{s}"] = [f"x = {u8s(x)}"]
        out[f"kf{n}"] = list(keccak256(x))
    files["p2step"] = [f"seed = {f(PUB_SEED)}", f"adrs = {f(0x20305)}", f"x = {f(SK)}"]
    out["p2step"] = hsa.sponge(hsa.TAG_CHAIN, [PUB_SEED, 0x20305, SK])

    for name, lines in files.items():
        d = os.path.join(root, name)
        if not os.path.isdir(d):
            raise SystemExit(f"gen.py: no circuit folder {d}")
        with open(os.path.join(d, "Prover.toml"), "w") as fh:
            fh.write("\n".join(lines) + "\n")
    with open(os.path.join(root, "expected.json"), "w") as fh:
        json.dump(out, fh, indent=1, sort_keys=True)
        fh.write("\n")
    sol_dir = os.path.join(root, "..", "sol", "fixtures")
    os.makedirs(sol_dir, exist_ok=True)
    with open(os.path.join(sol_dir, "wots.json"), "w") as fh:
        json.dump(hexed(sol), fh, indent=1, sort_keys=True)
        fh.write("\n")
    print(f"gen.py: wrote {len(files)} Prover.toml files and expected.json")


if __name__ == "__main__":
    main()
