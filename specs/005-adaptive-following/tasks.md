---
description: "Tasks of feature 005: Adaptive following of the Roadbook"
---

# Tasks: Adaptive following of the Roadbook

**Input**: Design documents from `specs/005-adaptive-following/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/adaptive-check.md, quickstart.md

**Tests**: tests first (constitution): each task of code follows the task of its test, written and failing.
Solver functions: one `describe("Module.Function")` in `tests/solver/<module>_spec.lua`
(`tools/check_solver.lua`), no local function, every line run. Behaviour of spec 005: one
`describe("FR-0xx …")` per requirement in `tests/adaptive/*_spec.lua`; the coverage spec of spec 005 is
written last (T040) so that every commit passes `tools/test.sh`.

**Organization**: by user story of spec.md after the solver foundation; each phase ends with
`tools/test.sh` green and one commit (header given at the checkpoint, Conventional Commits).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (another file, no dependency on an unfinished task).
- **[Story]**: US1–US3 of spec.md.

## Path Conventions

- Paths relative to the repository root. 120 columns, English, no luacheck directive; strings for the
  player through `L["…"]` with their translation in `Locales/frFR.lua`.
- Solver tests: `local RS = dofile("tests/solver/support.lua").solver()`, facts by
  `dofile("tests/solver/support.lua").facts(...)`, a context by `M.ctx(RS)`.
- Game tests: the harness of `tests/computation/support.lua` (`M.follow()`, `M.freeze(Geo, ...)`,
  `M.gameStep(kind, id, x)`) as the `describe("FR-041 …")` of `tests/computation/order_spec.lua` used it;
  a test replaces a name of `ns` between two files, never the code's text.
- Constants of the check in `Roadbook.lua`: `K.ADAPT_GAIN = 30` (s), `K.ADAPT_TICK = 3` (s),
  `K.ADAPT_MOVE = 10` (s of travel), `K.ADAPT_TIME = 1` (s), `K.ADAPT_EVALS = 400`, `K.ADAPT_DEBOUNCE = 1` (s).

---

## Phase 1: Setup

- [X] T001 Baseline: on branch `005-adaptive-following` `git status` shows only `.claude/settings.json`;
  `tools/test.sh` green (375 tests). Save to the scratchpad `bench-before/<case>.txt` the output of
  `lua5.1 tools/bench.lua tools/cases/<case>.lua --custom 14 --evals 1500 --steps` for the four cases of
  `tools/cases/` (compared at T013 and T041, SC-005), and note `Migrations.Current("settings")`
  (compared at T032, FR-010).
- [X] T002 [P] `Roadbook.lua`: add the constants above, right before the `K.NEARBY_RADIUS` block (the old
  constants stay until T035).

---

## Phase 2: Foundational: the solver's short search (blocks US1, US2)

**Purpose**: `Search.Order`, `Search.Incumbent`, `Plan.Reposition`, `Plan.Improve` and the incumbent of
`Plan.Run` (contracts/adaptive-check.md, data-model.md: Incumbent, Improvement, Result.kept). Tests first.

- [X] T003 [P] `tests/solver/search_spec.lua`: `describe("Search.Order")`: for keys equal to the keys of
  `P.placed` (a dungeon visit by its own `key`) in any order, returns `{ P.start, <the steps in that order> }`;
  returns `nil` for a missing key, an unknown key, a repeated key, or a different count.
- [X] T004 [P] `tests/solver/search_spec.lua`: `describe("Search.Incumbent")`: with `P.incumbent` = a feasible
  order better than the construction, `X.route` becomes it and `X.incumbentValue` is its value; worse than the
  construction: `X.incumbentValue` set, route unchanged; keys that do not match (`Search.Order` nil) or an
  infeasible order: `X.incumbentValue` nil. In `describe("Search.Run")`: `X.kept` is true when the incumbent
  (optimal, two groups) is not beaten, false when a strictly better route exists (`X.value < incumbentValue`),
  and nil without incumbent.
- [X] T005 [P] `tests/solver/plan_spec.lua`: `describe("Plan.Reposition")`: after `Plan.Reposition(P, pt(5000))`
  `P.player.pos` and `P.start.p` are `pt(5000)`; `P.facts.player.pos` and the original `P.player` table keep the
  old position; `P.W`, `P.net0`, `P.placed` are the same tables; `Simulate.Evaluate(P, route, ctx).travel[2]`
  is the walk from the new position.
- [X] T006 [P] `tests/solver/plan_spec.lua`: `describe("Plan.Improve")`: (a) two groups, A at x 0–300, B at x
  6000–6500, saved keys B then A, player at x 100: `saved - best` = the walk saved (computed with the `walk`
  factor of the file) and the best order has A first; (b) saved order already best: `best == saved`; (c)
  `nil, "mismatch"` when `keys` lack a placed step; (d) saved order infeasible (a pick-up whose
  `reqLevel` is above the level, quest not in the log) and a feasible order exists: `saved == math.huge`,
  `best` finite; (e) `M.ctx(RS, { maxEvals = 3 })` returns anyway, `evaluations` between 1 and 50.
- [X] T007 [P] `tests/solver/plan_spec.lua`: in `describe("Plan.Prepare")` `P.incumbent` is
  `facts.incumbent`; in `describe("Plan.Run")` `Result.kept` is true for an optimal incumbent, false for a
  worse one (total ≤ the incumbent's), nil without incumbent, and the Result without incumbent is identical to
  the one of the same facts before the change (same total and route with seed 12345).
- [X] T008 `Solver/Search.lua`: `Search.Order(P, keys)`: map each key to the step of `P.placed` with that
  `key`; returns the core `{ P.start, ... }` or `nil` (conditions of T003).
- [X] T009 `Solver/Search.lua`: `Search.Incumbent(X)`: when `X.P.incumbent`, `Search.Order`, then
  `Search.Complete` and `Order.Valid`; evaluate with `Simulate.Run`, set `X.incumbentValue` (finite values
  only), `Search.Try(X, core)`. `Search.Run`: call it right after `X.value = Simulate.Value(X.res)`; at the end
  `X.kept = X.incumbentValue ~= nil and X.value >= X.incumbentValue - 1e-6` (nil without incumbent).
- [X] T010 `Solver/Plan.lua`: `Plan.Prepare` sets `P.incumbent = facts.incumbent`; `Plan.Result` adds
  `kept = X.kept`.
- [X] T011 `Solver/Plan.lua`: `Plan.Reposition(P, pos)`: `P.player` replaced by a shallow copy with `pos`,
  `P.start = { kind = "start", p = pos }`; nothing else. Returns P.
- [X] T012 `Solver/Plan.lua`: `Plan.Improve(P, keys, ctx)`: `core = Search.Order(P, keys)` (nil → `nil,
  "mismatch"`); `X = Search.New(P, ctx)`; `X.core = core`; `X.res, X.route = Simulate.Run(P, core, ctx)`;
  `X.value = Simulate.Value(X.res)`; `saved = X.value`; `Search.Local(X)`; returns `{ saved = saved,
  best = X.value, evaluations = ctx.evals }`.
- [X] T013 Checkpoint: `tools/test.sh` green (solver coverage 100 % by `tools/check_solver.lua`); the four bench
  outputs equal the ones of T001 (`diff`); commit `feat(solver): short search from the saved order`.

---

## Phase 3: User Story 1 - The plan follows the player's real position (Priority: P1)

**Goal**: from the player's position the saved order is compared with a better one; a gain of 30 s or more
computes the Roadbook again, never to a worse plan.

**Independent Test**: with the game faked, a followed Roadbook of two distant groups, the player next to the
second: `CP.AdaptCheck(true)` calls `CP.Replan` with `{ adapt = true }`; at the same place after a plan kept,
nothing replaces the saved plan.

### Tests for US1 (write first, they fail)

- [X] T014 [US1] `tests/adaptive/check_spec.lua`: `describe("FR-001 the saved order is compared with a
  better one from the position")`: `Geo.Facts` replaced by a stub returning the facts of two groups, a frozen
  Roadbook with keys, `ns.RouteSolver.Plan.Improve` replaced by a recorder: `CP.AdaptCheck(true)` calls it once
  with the keys of the steps to come in saved order, the done steps and the `travel`, `hearth`, `bind`, `fm`
  steps left out, after `Plan.Reposition` to `PlayerPos()`; with a step without key (saved by 0.1.1) it is not
  called; a frozen dungeon step gives as key the solver's visit key (`instance#wave`, `Solver/Order.lua`), so
  that `Search.Order` accepts it.
- [X] T015 [US1] same file: `describe("FR-002 a gain of 30 s computes the Roadbook again")`: `Plan.Improve` stub
  returning `saved - best` = 29: `CP.Replan` not called; = 30: called once with `opts.adapt == true` and a
  message holding the formatted gain (`FormatTime`); `saved = math.huge`, `best` finite: called with the
  message of the infeasible case; `best = math.huge`: not called.
- [X] T016 [US1] same file: describe of US1 scenario 4 inside `FR-002`: `Geo.Recompute` with
  `re.opts.adapt` and `info.kept == true`: `Geo.Frozen()` is the same table afterwards, "No faster order found"
  is printed once, `CP.FocusNext` is not called; with `info.kept` false the plan is adopted as today.
- [X] T017 [P] [US1] `tests/adaptive/messages_spec.lua`: `describe("FR-009 messages translated")`: the three keys
  of T021 are present in `Locales/frFR.lua` (text search), each with a non-empty translation.
- [X] T018 [P] [US1] `tests/adaptive/solver_spec.lua`: `describe("SC-001 two distant groups")`: 100 lists
  generated with a fixed seed (group A x 0–300, group B x 6000–6500, 2–4 take/obj/turnin steps each, groups
  sometimes 100 yd apart), saved order B then A or A then B, player near A: the decision
  `saved - best >= 30` is true in 100 % of the lists whose real gain (A then B vs B then A evaluated by
  `Simulate.Evaluate`) is at least 30, and in none below.

### Implementation for US1

- [X] T019 [US1] `Roadbook.lua`: `CP.AdaptKeys()`: ordered `Geo.StepKey` of the steps to come of
  `Geo.Frozen().route` (index ≥ 2, `not CP.StepDone(st)`, kind not `travel`, `hearth`, `bind`, `fm`; a `dungeon` step by its visit key); `nil` when
  a step has no key.
- [X] T020 [US1] `Problem.lua` `Geo.Facts`: `opts.adapt` → `facts.incumbent = ns.CP.AdaptKeys()` (run time
  call). `Custom.lua` `Geo.ListRoute`: `info.kept = out.kept`. `Roadbook.lua` `Geo.Recompute`: when
  `re and re.opts and re.opts.adapt and info.kept`, no `Geo.AdoptPlan`; `CP.Recompute` callback: `if info and
  info.kept then Print(L["No faster order found: the Roadbook stays as it is."]) CP.RefreshButton() return end`
  before `Print(L["Roadbook computed."])`.
- [X] T021 [US1] `Locales/frFR.lua` (keys alphabetical): `"Faster order found (%s saved): "` → `"Ordre plus rapide
  trouvé (%s gagnées) : "`; `"Faster order found: "` → `"Ordre plus rapide trouvé : "`; `"No faster order found:
  the Roadbook stays as it is."` → `"Aucun ordre plus rapide : le Roadbook reste tel quel."`.
- [X] T022 [US1] `Roadbook.lua`: `CP.AdaptCheck(force)`: pos = `PlayerPos()`, `GeoReady()`; `a = CP.adapt` (facts, P
  cached in it); without cache, `Geo.Facts(pos, {})` inside a coroutine run by `Geo.RunSliced` then
  `Plan.Prepare`; `Plan.Reposition(a.P, pos)`; `keys = CP.AdaptKeys()` (nil: stop); `ctx =
  RouteSolver.Context.New{ clock = function() return debugprofilestop() / 1000 end, pause = Geo.Yield, seed = 12345, maxTime =
  K.ADAPT_TIME, maxEvals = K.ADAPT_EVALS }`; `Plan.Improve`; on done: `gain = saved - best`; if `best` finite and
  `gain >= K.ADAPT_GAIN` then `CP.Replan(string.format(L["Faster order found (%s saved): "], FormatTime(gain))`
  (or `L["Faster order found: "]` when `saved == math.huge`)`, { adapt = true })`. `CP.Replan` is called from the
  `onDone` of `Geo.RunSliced` (after `State.co = nil`, so it is not refused). Gates and state of US2
  come at T028 and T029; here `force` is the only way in.
- [X] T023 Checkpoint: `tools/test.sh` green; commit `feat(roadbook): compute again when a faster order
  exists`.

---

## Phase 4: User Story 2 - No needless computation (Priority: P1)

**Goal**: the check runs every 3 s and at arrivals, for a clear gain, once per situation, never while busy.

**Independent Test**: a gain of 29 s: nothing; of 31 s: one `CP.Replan`, none again while position, list, plan
and ways back stay.

### Tests for US2 (write first)

- [X] T024 [US2] `tests/adaptive/triggers_spec.lua`: `describe("FR-003 every 3 s and at each arrival")`:
  `Events.lua` creates a ticker of `K.ADAPT_TICK` calling `CP.AdaptCheck` (log of `C_Timer.NewTicker`);
  `CP.OnGameEvent("FQP_TAXI_LANDED")`, `("FQP_HEARTH_ARRIVED")`, `("ZONE_CHANGED_NEW_AREA")` fired three times
  in a row schedule one `CP.AdaptCheck(true)` after `K.ADAPT_DEBOUNCE` s; a second `CP.AdaptCheck` while the first one's
  coroutine is `State.co` returns at once (one at a time).
- [X] T025 [P] [US2] `tests/adaptive/state_spec.lua`: `describe("FR-004 a search per situation")`: not due when
  the position moved by less than `K.ADAPT_MOVE` × speed and list token, plan table, level and ways back
  (`Geo.RecallChanged`) are as stamped; due when moved by that distance, or `State.customToken`, the plan table,
  `UnitLevel`, the keys to come (a step marked done by `Geo.MarkDone`, the plan table unchanged) or the ways back
  changed, the cached facts and P being rebuilt (they hold the ways back too); not due again after a check that kept or found no gain; not due right
  after `Geo.AdoptPlan` at the same place (stamp), due after moving.
- [X] T026 [P] [US2] `tests/adaptive/gates_spec.lua`: `describe("FR-001 gates")`: no `Geo.Facts`, no
  `Plan.Improve` call when `CP.Busy()`, `CP.flying`, combat, dead, `Geo.ServicePending()`, `State.computing`,
  `State.co`, `Geo.Paused()`, not `Geo.Tracking()`, no `Geo.Frozen()`, `PlayerPos()` nil, `GeoReady()` false.
- [X] T027 [P] [US2] `tests/adaptive/cost_spec.lua`: `describe("FR-005 spread over frames, measured")`: the
  check runs through `Geo.RunSliced`, its context has `pause == Geo.Yield`, `maxTime == K.ADAPT_TIME`,
  `maxEvals == K.ADAPT_EVALS`; two checks at different positions call `Geo.Facts` once (cache); each search
  writes one `Geo.Trace("adapt", …)` line holding the elapsed time of the search, the time of the facts
  reading when it ran, and the gain; a computation started
  meanwhile (`State.co` replaced) leaves the saved plan untouched.

### Implementation for US2

- [X] T028 [US2] `Roadbook.lua`: `CP.AdaptReady()` (gates of T026, true when all pass), `CP.AdaptStamp(facts, P)`
  (sets `CP.adapt = { pos, level, token = State.customToken, plan = Geo.Frozen(), keys = table.concat(
  CP.AdaptKeys() or {}, ","), recall = Geo.RecallState(), facts, P }`), `CP.AdaptDue(pos)` (conditions of T025;
  `speed` = `TravelSpeed()`, imported from `ns.TravelSpeed` of `Geo.lua`).
- [X] T029 [US2] `Roadbook.lua`: `CP.AdaptCheck(force)` calls `CP.AdaptReady()` and (not `force` or no stamp)
  `CP.AdaptDue(pos)`; stamps after each search (kept, no gain, mismatch or replan) so the same situation is
  not searched twice; `Geo.AdoptPlan` calls `CP.AdaptStamp()` without facts (cache rebuilt at the next due
  check); the trace line of T027.
- [X] T030 [US2] `Roadbook.lua`: `CP.AdaptSoon()`: one `C_Timer.After(K.ADAPT_DEBOUNCE)` calling
  `CP.AdaptCheck(true)` (token: only the last schedule runs); called at the top of `CP.OnGameEvent` for
  `FQP_TAXI_LANDED`, `FQP_HEARTH_ARRIVED`, `ZONE_CHANGED_NEW_AREA` (before any early return). `Events.lua`:
  `C_Timer.NewTicker(K.ADAPT_TICK, function() Guard(CP.AdaptCheck) end)` next to the old ticker.
- [X] T031 Checkpoint: `tools/test.sh` green; commit `feat(roadbook): checks at a calm pace, once per
  situation`.

---

## Phase 5: User Story 3 - One rule replaces "steps on the spot first" (Priority: P2)

**Goal**: the 150 yd and capital rule, its constants, checks and strings are gone; the solver's order rules
alone decide what can come first.

**Independent Test**: none of the removed names exists; a turn-in of an unfinished quest never comes first.

### Tests for US3 (write first)

- [X] T032 [P] [US3] `tests/adaptive/removal_spec.lua`: `describe("FR-007 the old rule is gone")`:
  `CP.NearbyCheck`, `CP.RouteRules`, `CP.StepLevelOk`, `CP.nearSeen`, `Geo.ApplyNearFirst`,
  `Geo.StepsReachable`, `Geo.MaxQuestLevel`, `K.NEARBY_RADIUS`, `K.NEARBY_KINDS` are nil; `Geo.Facts(pos,
  { near = {...} })` adds no rule. `describe("FR-008 unchanged recomputations")`: `CP.CheckLanding`,
  `CP.Reroute`, `CP.RecallCheck`, `CP.AheadCheck` exist. `describe("FR-010 no saved data change")`:
  `Migrations.Current("settings")` equals the value noted at T001.
- [X] T033 [P] [US3] `tests/adaptive/rules_spec.lua`: `describe("FR-006 only the solver's rules")`: facts of one
  quest (take, obj, turnin), player next to the turn-in: `Plan.Improve`'s best order keeps the turn-in after the
  objective (best is feasible); an objective of a quest five levels above the character comes first when it
  saves time (no level limit of the check).
- [X] T034 [US3] `tests/computation/order_spec.lua` `describe("FR-041 steps on the spot first")`: rewritten:
  one `it("is amended by spec 005: no fixed radius, one check of the time left")` asserting `CP.NearbyCheck`
  and `K.NEARBY_RADIUS` are nil and `CP.AdaptCheck` exists (the behaviour is in `tests/adaptive/`).

### Implementation for US3

- [X] T035 [US3] Remove: `CP.NearbyCheck`, `K.NEARBY_RADIUS`, `K.NEARBY_KINDS`, `CP.nearSeen`, `CP.StepLevelOk`,
  `CP.RouteRules` and the 3 s `CP.NearbyCheck` ticker (`Roadbook.lua`, `Events.lua`); `Geo.ApplyNearFirst`,
  `Geo.StepsReachable` (`Custom.lua`); `Geo.MaxQuestLevel` (`Planner.lua`, keep `Geo.IsEliteQuest`, used by
  `UI/QuestDesc.lua`); the `opts.near` branch of `Geo.Facts` (`Problem.lua`) and its mention in the comment of
  `CP.Replan`'s callers; `K.MAX_ELITE_GAP` and the elite settings stay (read by `UI/Settings.lua`
  and `Core.lua`).
- [X] T036 [US3] Remove their tests: delete `tests/test_near_first.lua`; in `tests/test_roadbook_follow.lua` the
  section "3. steps on the spot first"; in `tests/test_elite.lua` the `Geo.MaxQuestLevel` checks;
  `t.replans`/`opts.near` helpers of `tests/computation/support.lua` if unused; `Locales/frFR.lua`:
  `"Step nearby first: "` and `"Steps in this city first: "`.
- [X] T037 Checkpoint: `tools/test.sh` green; commit `refactor(roadbook): drop the fixed-radius steps on the
  spot first`.

---

## Phase 6: Polish and cross-cutting

- [ ] T038 [P] `tools/bench.lua`: option `--improve`: after `Plan.Run`, `P = Plan.Prepare(F)`, keys of the Result's
  quest steps in order, `Plan.Reposition(P, <point of the last step>)`, `Plan.Improve` with
  `K.ADAPT_TIME`/`K.ADAPT_EVALS` limits and the processor clock: prints seconds, `saved`, `best`, gain, and the seconds of `Plan.Prepare` apart; header
  and usage updated. Run on `hunter-orgrimmar-20q` and write the figures in `research.md` R9 (SC-002 bench).
- [ ] T039 [P] `README.md`: replace the "Steps on the spot first" bullet by "Adaptive following" (what the check
  does, the 30 s gain, once per situation, paused by the pause of the tracking, no setting); `CLAUDE.md`: file
  table rows `Roadbook.lua` (`CP.AdaptCheck`, `AdaptKeys`, `AdaptReady`, `AdaptDue`, `AdaptStamp`, `AdaptSoon`;
  drop `CP.NearbyCheck`), `Custom.lua` (drop `Geo.ApplyNearFirst`, `Geo.StepsReachable`), `Problem.lua`
  (`opts.adapt`), `Solver/` (`Plan.Reposition`, `Plan.Improve`, `facts.incumbent`); `specs/003-roadbook-
  computation/spec.md` FR-041: add "Amended by spec 005 (adaptive following)".
- [ ] T040 `tests/adaptive/coverage_spec.lua`: `describe("FR coverage of spec 005")`:
  `Coverage.Missing("specs/005-adaptive-following/spec.md", "tests/adaptive")` is `{}` (written last).
- [ ] T041 `tools/test.sh` green; the four bench outputs equal the ones of T001 (SC-005); `git status` shows only the
  files of this feature (`.claude/settings.json` untouched); `tools/install.sh` for the in-game test.
- [ ] T042 Report to the maintainer (in French): checks, bench figures of T038, the checks of SC-004 to do in
  game (quickstart), then on request `chore(release): 0.3.0` (`## Version` of `ForeverQuestPlanner.toc`), merge
  `--no-ff`, annotated tag `v0.3.0`, push.

---

## Requirement coverage

| Requirement | Tasks |
|---|---|
| FR-001 | T006, T012, T014, T019, T022, T026, T028 |
| FR-002 | T004, T009, T015, T016, T020, T022 |
| FR-003 | T024, T030 |
| FR-004 | T025, T028, T029 |
| FR-005 | T027, T029, T038 |
| FR-006 | T033 |
| FR-007 | T032, T034, T035, T036 |
| FR-008 | T032 |
| FR-009 | T017, T021 |
| FR-010 | T032 |
| SC-001 | T018 · SC-002 T027, T038 · SC-003 T025 · SC-004 T042 (in game) · SC-005 T013, T041 |

## Dependencies and execution order

- Phase 1 → Phase 2 (blocks everything) → Phase 3 (US1) → Phase 4 (US2: modifies `CP.AdaptCheck` of US1) →
  Phase 5 (US3, independent of US2 but removes the old ticker next to the new one) → Phase 6.
- In a phase, tests before code; tasks in the same file are sequential.
- Parallel: T002 with T003–T007 (other files); T003–T007 (four spec files, no dependency); T017, T018 with
  T014–T016; T025–T027; T032, T033; T038, T039.

## Implementation strategy

MVP = Phases 1–3: the check works on demand (`CP.AdaptCheck(true)`) and can be tried through the tests; Phase 4
makes it automatic and calm; Phase 5 retires the old rule so only one answer remains (DRY). Release only after
the maintainer's in-game checks (SC-004).
