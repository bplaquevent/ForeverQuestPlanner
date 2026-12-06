# Quickstart: Solver rewrite

1. Checks: `tools/test.sh` (Docker running) — every module spec, requirement coverage of specs 003 and
   004, `tools/check_solver.lua` (one describe per function, no local function, every line run).
2. Capture (phase 2): `tools/install.sh`, in game build a list, `/fqp dump`, `/reload`; then
   `lua5.1 tools/bench.lua <SavedVariables> --char <name> --save <case>`.
3. Compare (phases 3–8): `lua5.1 tools/bench.lua tools/cases/<case>.lua --compare --evals 16000 --steps`:
   no mandatory rule broken by the new route; total ≤ 1.02 × the former route's order evaluated by the
   new solver (SC-004).
4. Speed (phase 8): in game, a list of 20 quests: the Roadbook arrives within 30 s, the game playable;
   the routes evaluated are recorded in research.md R11 (SC-005, SC-006).
5. Switch (phase 9): load 0.2.0 on a character with a list and Roadbook saved by 0.1.1: both are there,
   the Roadbook follows and computes again (SC-008); `grep -n "ns.Solver\b" *.lua UI/*.lua` gives
   nothing (SC-007).
