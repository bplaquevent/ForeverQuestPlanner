# Contract: /fqp dump facts (ForeverQuestPlannerBench)

`ForeverQuestPlannerBench[char]` gets `facts` (data-model.md, Facts) and `version` = the `capture`
set's new current version; until the switch it also keeps the former problem fields. `tools/bench.lua`
reads `facts`; a capture without it is reported "captured before facts" and only the former solver
runs on it. `--compare` evaluates the former route's order with the new solver (steps mapped by quest
id, kind, place or objective index) and prints it beside the new route's total (SC-004). With a list,
the capture also holds `measure`: the evaluations of `Simulate.Evaluate` in 30 s in game, printed by
`--facts` as evaluations per second (SC-006). `--save NAME` writes it into `tools/cases/`.
