# Research: Solver rewrite

## R1. Quest XP: Questie's function and Forever's fractions

- **Decision**: our own formula, with Forever's fractions: 100 % up to quest level + 5, 80 % at + 6,
  60 % at + 7, 50 % from + 8, rounded to 5, 10, 25, 50 as today (FR-030). Quest level and base XP read
  from QuestieDB `QuestXP.db` as today (`QuestData.lua:26-35`).
- **Rationale**: `QuestXP:GetQuestLogRewardXP` (`Questie/Database/QuestXP/QuestieXP.lua:104`) belongs
  to Questie, an optional dependency, and reads `UnitLevel("player")`: it cannot give the XP at a
  future level, and no code path may need an optional addon. Its Forever branch (`Questie.IsForever`,
  line 66) is the source of the fractions. QuestieDB exposes the data only (`src/support/data.lua`).
  No monster XP function exists in either addon: ours stays (spec 003 FR-031).
- **Alternatives**: calling Questie when present (two sources, rejected: DRY, Dependencies); Classic
  fractions (contradicts the server).

## R2. Module layout and reuse of the current algorithms

- **Decision**: the modules of plan.md, functions as table fields (`tools/check_solver.lua`). Each file
  starts with `local _, ns = ...`, imports `local RouteSolver = ns.RouteSolver`, ends with
  `-- Shared with the next files.` then `RouteSolver.<Module> = <Module>`. A current algorithm
  (Floyd-Warshall of passes, Dijkstra of flights, construction by cheapest insertion, relocate moves,
  destroy and rebuild) is carried over only with its rule's checks written first and failing.
- **Rationale**: one responsibility per module, stubbable calculations (SOLID, IX), no needless new
  algorithm (KISS). The ~540 unreachable lines of `Solver.lua` (duration and level goals, candidates,
  mixed mode) are not carried over.

| Alternative | Conforms | Deviates |
|---|---|---|
| **Modules beside, then switch** (retained, 2026-11-28) | VI, IX, X, VII at the end | VII during phases 1–8 (tracked) |
| Refactor `Solver.lua` in place | XI | VIII: regressions mixed with decided changes |

## R3. Clock, pause and randomness

- **Decision**: `RouteSolver.Context.New{ clock, pause, seed, maxTime, maxEvals }`, passed to every
  search function; no module-level state. The game passes `debugprofilestop() / 1000` and `Geo.Yield`;
  the bench `os.clock` and a no-op; tests their own.
- **Rationale**: today `S.clock` and `S.yield` are global fields never reset (`Solver.lua:787-788`),
  shared by every caller. A context makes two computations independent (IX: clock and randomness are
  the only injected ports).

## R4. Mandatory required level (FR-006, FR-007)

- **Decision**: before the search, `Order.LeftOut` computes for each quest the highest level reached
  when every other quest it does not lead to is done first (the current `LevelReach`, moved); a quest
  below its required level is left out, then its follow-ups (FR-007). In the search, a pick-up is
  placed only after the first step whose level reaches its requirement; `Simulate` reports a route
  breaking it as infeasible, and the search never keeps one.
- **Rationale**: Q1; no penalty in the route's value (FR-005).
- **Alternatives**: a large penalty (rejected by Q1: arbitrary, may still give a refused route).

## R5. Danger per piece (FR-011, FR-012)

- **Decision**: each straight piece of a walk is sampled at 0, 25, 50, 75, 100 %; the walk's time is
  Σ piece length × (1.5 when the piece is dangerous, else 1) / speed.
- **Rationale**: KD-001 and OQ-001; the per-piece sum keeps the cache by (a, b, level) of today.

## R6. Objective points and hunting spots by travel time (FR-014, FR-024)

- **Decision**: the facts carry the sampled points (spec 003 FR-014) and the spawns (≤ 400) of each
  objective; `Spots.Build` makes the spots in the solver; the point or spot is chosen at evaluation as
  the one minimising travel from the previous step plus the time on the spot, among the 8 most
  populated spots and the sampled points, the travel cached per network and level.
- **Rationale**: FR-002 (no spot before the solver) and OQ-016. Its cost is measured on the bench in
  phase 8 (SC-006); the 8 candidates are spec 003's own limit.

## R7. Reasons and warnings: codes, not texts

- **Decision**: the solver gives codes with arguments (contracts/route-solver.md); `Custom.lua` turns
  them into `L["…"]` texts, with their French translations.
- **Rationale**: `Solver/` has no game API and no locale (IX); the texts stay in `Locales/`.

## R8. Saved Roadbooks of 0.1.1 (FR-029)

- **Decision**: a numbered step of the `settings` set (`Migrations.lua`) drops `levelWarn` from the
  saved Roadbook's tasks; every other saved field keeps its meaning, except `step.xp`, which now holds
  the rested bonus (FR-023): an old Roadbook shows its former figures until computed again.
- **Rationale**: Saved Data Migrations rule; `RoadbookStore.lua` `TASK_FIELDS` loses `levelWarn`.

## R9. Captures and bench (FR-028)

- **Decision**: `/fqp dump` saves `facts` (contracts/capture.md) beside the former problem until the
  switch, then facts only; a new version of the `capture` set marks them; older captures are kept and
  the bench says they hold no facts. The cases of `tools/cases/` are replaced by new captures made in
  game by the maintainer (phase 2). `tools/bench.lua --compare` runs both solvers on one capture
  (SC-004) until the switch.
- **Rationale**: the old captures hold values computed by the game (spec Assumptions); saved data is
  never erased because its form changed.

## R10. Spec 003's checks and requirement coverage

- **Decision**: at the switch, the ~50 checks of `tests/computation/` calling `Solver.lua` call the API
  of contracts/route-solver.md; their expected values change only for the requirements named in
  Decisions (SC-002). `tests/coverage.lua` holds the coverage check of `coverage_spec.lua`, used by
  `tests/computation/coverage_spec.lua` (spec 003, `tests/computation/`) and
  `tests/solver/coverage_spec.lua` (spec 004, `tests/solver/`).
- **Rationale**: one coverage rule (DRY); spec 003 keeps describing the kept rules.

## R11. Measuring in game (SC-005, SC-006)

- **Decision**: after phase 8, a test build: `/fqp dump` also records stats of `Simulate.Evaluate`
  repeated on the list's order for 30 s in the computation's coroutine; `tools/bench.lua --facts` prints
  the evaluations per second, written here before the search is tuned (SC-006). `Plan.Run`'s own figure
  is read again at the switch (T048).
- **Rationale**: the game/bench speed ratio was never measured (plan of 2026-11-28).
- **Measured** (2026-12-06, case `tools/cases/hunter-orgrimmar-20q.lua`: 20 quests, 42 placed steps, the
  list's order): 16 260 evaluations in 30 s in game, 542 per second; the bench, 2 661 per second: the game
  is about 4.9 times slower. Within 30 s in game the search of a 20-quest list gets about 16 000
  evaluations, under the 40 000 of `maxEvals`: the time limit, not the evaluations, ends it (T037 tunes the
  search for that budget).
