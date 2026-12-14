# wots_k: UltraHonk proving stopped at the 10 GB memory cap

`bash scripts/prove.sh uh <dir> 1 wots_k` (bb 5.3.0, 17,910,152 gates, so a 2^25 trace) ran in a systemd scope with
MemoryMax=10G and MemorySwapMax=0. The scope ended with result `oom-kill` after 97 s (2026-12-14 05:34:04 to
05:35:41 UTC), during `bb prove`, before any proof was written. The cap is the batch's fixed per-job limit and was not
raised. No prove time or proof size is reported for this circuit; the gate count stands as MEASURED.
