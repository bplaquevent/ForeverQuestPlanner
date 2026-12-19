# Data Model: Adaptive following of the Roadbook

- **Gain** (not saved): `saved - best`, seconds; `saved` = `Simulate.Value` of the saved order from the
  position, `best` = value of the best order found by `Plan.Improve`; infinite `saved` with a finite `best`
  is a gain; both infinite: none.
- **Search state** (`CP.adapt`, not saved): `{ pos, level, token = State.customToken, plan = the Frozen
  table, keys = the keys to come joined, recall = Geo.RecallState(), facts, P }`; a new search is due when the
  position moved by `10 × speed` or `token`, `plan`, `keys`, `level` changed or `Geo.RecallChanged(recall, now)`;
  a change of `token`, `plan`, `keys`, `level` or the ways back (the facts hold them) drops the cached facts and
  P; a move alone keeps them (a step done changes `keys` only: `Geo.MarkDone` changes the step in place).
- **Incumbent** (`facts.incumbent`): ordered keys of the steps to come of the saved plan: the placed steps by
  `Geo.StepKey` (quest steps, dungeon visits, services), the flight paths activated and the binds by
  `Plan.ExtraKey` (`fm:<node>`, `bind:<continent>:<x>,<y>` of the inn's point), without `travel` and `hearth`.
  `Search.Order` reads them back; a placed step missing, or a flight path known or an inn absent from the facts,
  is a mismatch. Optional; absent in captures.
- **Aboard sample** (`CP.adaptSample`, not saved): `{ pos, t = GetTime() }` of the last check; faster than
  `K.ADAPT_ABOARD` (1.5) times the travel speed since it, the player is on a boat or a zeppelin (FR-001).
- **Improvement** (result of `Plan.Improve`): `{ saved, best, evaluations }`, or `nil, "mismatch"`.
- **Result.kept**: boolean added to the solver's Result, true when the incumbent was not beaten.
- Saved data: unchanged (no migration).
