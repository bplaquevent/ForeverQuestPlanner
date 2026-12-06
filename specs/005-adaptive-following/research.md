# Research: Adaptive following of the Roadbook

- **R1 Reusable component**: none. The criterion compares two values of our own solver; a GPS-style
  off-route detection with a threshold (hysteresis) is the known pattern. Decision: own code.
- **R2 Where the short search lives**: `Plan.Improve(P, keys, ctx)`: the saved order of the steps to come
  (their keys) is evaluated (`Simulate.Run`, with its teleports), then `Search.Local` improves it within the
  context's limits (about 400 evaluations ≈ 0.7 s at 542 per second, sliced). Rejected: `Plan.Run` with a
  small budget (cold start, unreliable gains); evaluation only (finds nothing).
- **R3 Cost**: `Geo.Facts` reads the game and is heavy; only the position changes between checks. The facts
  and P are cached with the saved plan; `Plan.Reposition(P, pos)` replaces `P.player` (copy with the new
  position) and `P.start`. The cache is dropped when the list, the saved plan, the keys to come (a step done: `Geo.MarkDone`
  changes the step in place), the ways back or the character's level change (FR-004's state). Rejected: `Geo.Facts` per check (seconds).
- **R4 Never worse**: `facts.incumbent` (the saved keys in order) is tried first by `Search.Run`
  (`Search.Try`): the result is never worse; `Result.kept` is true when no strictly better route was found.
  The game then keeps the saved plan and says so once (US1 scenario 4). Bonus: every recompute is warm-started.
  Routes of the saved bench cases are unchanged (no incumbent in captures, SC-005).
- **R5 Triggers**: ticker every 3 s plus an immediate check (debounced 1 s) on the end of a flight, the
  hearthstone arrival and a zone change (events already in `CP.OnGameEvent`). A check starts only when the
  position moved by at least 10 s of travel at the player's speed since the last search, or the state
  changed (FR-004).
- **R6 Threshold**: `K.ADAPT_GAIN` = 30 s, absolute; the saved order infeasible now (a pick-up below its
  level…) with a feasible better order counts as a gain; neither feasible: nothing.
- **R7 Slicing and one at a time**: the check runs in a coroutine through `Geo.RunSliced` like a computation
  (frames of `K.SLICE_MS`); it starts only when `State.co`, `State.computing` are empty; a computation
  started meanwhile replaces it (nothing is lost: the check changes nothing until its end).
- **R8 Mismatch**: the saved keys must be exactly the placed steps of P (done steps excluded). A step saved by
  0.1.1 has no key, a list or quest change leaves different steps: no check (those have their own triggers).
- **R9 Measure**: bench `--improve` (time of a check on a saved case); in game one `Geo.Trace("adapt", …)`
  line per search with its elapsed time, read with `/fqp trace` (SC-002). The reading of the game's facts
  (`Geo.Facts`, spread over frames, after a step done or a change of list) is timed and recorded apart: the
  1 s of SC-002 is the search's, the 20 ms per frame applies to both.
  Bench (`tools/bench.lua <case> --improve`, processor seconds, limits 1 s and 400 evaluations): `hunter-orgrimmar-20q`
  prepare 0.018 s, check 0.225 s; `shaman-orgrimmar-20q` 0.022 s, 0.667 s; `hunter-tarides-12q` 0.017 s, 0.119 s;
  `druid-zephras-5q` 0.013 s, 0.055 s: under 1 s everywhere. In game: to measure (T042, `/fqp trace`).

## Alternatives × principles

Rows: the options of each decision; columns: constitution principles that differ between them. Chosen in bold.

| Decision | Option | VI SOLID | VII DRY | VIII KISS | IX hexagonal | XI practices | Spec |
|---|---|---|---|---|---|---|---|
| D1 where the short search lives | A1 `Plan.Run` with a small budget | ok | ok | ok | ok | ok | Cold start: poor order in 0.5 s, many false gains (FR-002 unreliable) |
| | **A2 `Plan.Improve`: the saved order evaluated, then `Search.Local` from it** | ok: one function, API module | ok: reuses `Simulate.Run`, `Search.Local` | ok: ~15 lines | ok: pure, tested without the game | ok: like `Plan.Run` | FR-001 |
| | A3 evaluation only | ok | ok | ok | ok | ok | Cannot find a better order: FR-002 unmet |
| D2 cost per check | B1 `Geo.Facts` at every check | ok | ok | ok | ok | ok | Seconds of game reading every 10 s of walking: fails SC-002 |
| | **B2 facts and P cached while the list, plan and ways back do not change; `Plan.Reposition(P, pos)`** | ok | ok | one cache, one invalidation key | ok | ok: like `Geo.givers` | FR-004, SC-002 |
| D3 never worse than the saved plan | C1 adopt every recomputed plan | ok | ok | ok | ok | ok | Scenario 4 unmet (a worse plan could replace the saved one) |
| | **C2 `facts.incumbent` (saved order) tried first by `Plan.Run`; `Result.kept` when none better** | ok | ok: one rule for every recompute | ok | ok | ok | US1 scenario 4 |
| | C3 compare in the game after the recompute | ok | game computes a time: breaks FR-003 of spec 004 | ok | no | ok | breaks spec 004 |
| D4 triggers | D-a ticker of 3 s only | ok | ok | ok | ok | ok: as today | Arrival seen up to 3 s late (still within SC-004's 10 s) |
| | **D-b ticker of 3 s + arrival events (end of flight, hearthstone arrival, zone change)** | ok | ok: same check | ok | ok | ok: events already handled in `CP.OnGameEvent` | FR-003 |

Result: A2, B2, C2, D-b. Constitution: I n/a (no input handling); II `debugprofilestop`, `coroutine`, events as
today; III Lua 5.1 only; IV semver minor (0.3.0), Conventional Commits; V no component to reuse (the solver
is ours); X known pattern: GPS off-route detection with rerouting and a threshold (hysteresis), model-
predictive replanning; saved data: none changes (FR-010), so no migration.
