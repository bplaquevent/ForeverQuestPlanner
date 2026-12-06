# Data Model: Adaptive following of the Roadbook

- **Gain** (not saved): `saved - best`, seconds; `saved` = `Simulate.Value` of the saved order from the
  position, `best` = value of the best order found by `Plan.Improve`; infinite `saved` with a finite `best`
  is a gain; both infinite: none.
- **Search state** (`CP.adapt`, not saved): `{ pos, level, token = State.customToken, plan = the Frozen
  table, recall = Geo.RecallState(), facts, P }`; a new search is due when the position moved by
  `10 × speed` or `token`, `plan`, `level` changed or `Geo.RecallChanged(recall, now)`.
- **Incumbent** (`facts.incumbent`): ordered keys (`Geo.StepKey`) of the steps to come of the saved plan,
  quest steps only (no `travel`, `hearth`, `bind`, `fm`). Optional; absent in captures.
- **Improvement** (result of `Plan.Improve`): `{ saved, best, evaluations }`, or `nil, "mismatch"`.
- **Result.kept**: boolean added to the solver's Result, true when the incumbent was not beaten.
- Saved data: unchanged (no migration).
