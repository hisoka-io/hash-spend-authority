# wots_k_nr: compile stopped at the 10 GB memory cap

`bash scripts/r1cs.sh <dir> wots_k_nr` ran inside a systemd scope with MemoryMax=10G and MemorySwapMax=0. `nargo
compile` (nargo 1.0.0) of WOTS+ over plain-Noir Keccak-f[1600] (1,023 permutations) was killed by the OOM killer
after 196 s (scope result `oom-kill`, 2 min 59 s CPU), before `provekit-cli circuit-stats` started, so `r1cs.tsv`
here has no rows. The cap is the batch's fixed per-job limit and was not raised. RESULTS.md gives this circuit's
R1CS count as DERIVED from the per-chain slices (`chains1_k_nr`, `chains4_k_nr`) and the Keccak slices instead.
