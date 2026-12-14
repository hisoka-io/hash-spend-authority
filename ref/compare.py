"""compare.py <expected.json> <circuit> <nargo execute log>: the circuit output printed by nargo must equal the value
ref/hsa.py expects. Prints one OK or MISMATCH line; exit 1 on mismatch."""
import json
import re
import sys

exp_all = json.load(open(sys.argv[1]))
name, log = sys.argv[2], open(sys.argv[3]).read()
m = re.search(r"Circuit output: (.*)", log)
if not m:
    print(f"MISMATCH {name}: no circuit output in log")
    sys.exit(1)
got = [int(x, 16) for x in re.findall(r"0x[0-9a-fA-F]+", m.group(1))]
if not got:
    got = [int(x) for x in re.findall(r"\d+", m.group(1))]
base = name[:-3] if name.endswith("_nr") else name
if base in exp_all["note"] or name in exp_all["note"]:
    want = exp_all["note"].get(name, exp_all["note"].get(base))
elif base in exp_all:
    want = exp_all[base]
    want = want if isinstance(want, list) else [want]
else:
    print(f"MISMATCH {name}: no expected value")
    sys.exit(1)
if got == want:
    print(f"OK {name}: {len(got)} values")
else:
    print(f"MISMATCH {name}: got {got} want {want}")
    sys.exit(1)
