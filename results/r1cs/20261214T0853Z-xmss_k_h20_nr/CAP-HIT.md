# xmss_k_h20_nr: compile stopped at the 10 GB memory cap

`bash scripts/r1cs.sh <dir> xmss_k_h20_nr` ran inside a systemd scope with MemoryMax=10G and MemorySwapMax=0 on
2026-12-14. `nargo compile` (nargo 1.0.0) of XMSS h=20 over plain-Noir Keccak-f[1600] was killed by the OOM killer
after 212 s (scope result `oom-kill`, 2 min 15 s CPU), before `provekit-cli circuit-stats` started, so `r1cs.tsv`
here has no rows. The cap is the batch's fixed per-job limit and was not raised. RESULTS.md gives this circuit's R1CS
count as DERIVED from the slices instead.
