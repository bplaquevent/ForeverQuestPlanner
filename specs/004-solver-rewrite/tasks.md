---
description: "Tasks of feature 004: Solver rewrite"
---

# Tasks: Solver rewrite

**Input**: Design documents from `specs/004-solver-rewrite/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/route-solver.md,
contracts/capture.md, quickstart.md

**Tests**: tests first (constitution, plan): each module's spec is written and fails before its code.
`tools/check_solver.lua` requires one `describe("Module.Function")` per function of `Solver/`, no local
function, every line run.

**Organization**: by delivery phase of plan.md, each serving its user story; order by dependency (the
simulation needs XP, travel, time on the spot, rules and teleports). Each phase ends with
`tools/test.sh` green and one commit, its header given at the phase's checkpoint (Conventional
Commits). Nothing reaches the player before Phase 11. The requirement coverage check of spec 004 is
written last (T049), so that every commit passes `tools/test.sh`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (another file, no dependency on an unfinished task).
- **[Story]**: US1–US9 of spec.md.

## Path Conventions

- Paths relative to the repository root.
- A module file `Solver/<M>.lua`: `local _, ns = ...`, `local RouteSolver = ns.RouteSolver` (and the
  modules it calls, `local XP = RouteSolver.XP`), `local <M> = {}`, functions `function <M>.Name(...)`
  only (no local function, calls through the table), then `-- Shared with the next files.` and
  `RouteSolver.<M> = <M>`. Added to `ForeverQuestPlanner.toc` right after the previous `Solver/` line
  (the first right after `Solver.lua`), in the order of this file.
- No game API, no `ns.L`, no global in `Solver/`; clock, pause and randomness come from the context
  (research R3). Inputs are never changed; caches live in the prepared problem or the context.
- A spec `tests/solver/<m>_spec.lua` loads the solver with
  `local RS = dofile("tests/solver/support.lua").solver()`; it has one `describe("<M>.<Name>")` per
  function and, inside the module's spec, one `describe("FR-0xx <statement>")` per requirement of spec
  004 the task names (coverage, T002). Values: spec 004, else spec 003 (FR-001).
- "Carried from" names the code whose behaviour is kept, unless the task says what changes; carried
  code is rewritten to the conventions, its unreachable branches (duration and level goals, candidates,
  mixed mode, research R2) dropped.
- 120 columns, English, no luacheck directive; strings for the player only in the game side, through
  `L["…"]` with `Locales/frFR.lua`.

---

## Phase 1: Setup (Shared Infrastructure)

- [X] T001 Move the coverage check of `tests/computation/coverage_spec.lua` into `tests/coverage.lua`:
  `Coverage.Missing(specPath, dir)` returns the sorted `FR-xxx` of the spec's bold `**FR-xxx**` with no
  `describe("FR-xxx"` (followed by a space or `"`) in the `_spec.lua` files of `dir` other than
  `coverage_spec.lua` (lfs, else `ls`, as today). `tests/computation/coverage_spec.lua` keeps its describe
  and calls `Coverage.Missing("specs/003-roadbook-computation/spec.md", "tests/computation")`.
- [X] T002 [P] Check that `tests/computation/coverage_spec.lua` passes through `tests/coverage.lua`;
  spec 004's coverage spec is written last (T049).
- [X] T003 `tests/solver/support.lua`: `M.solver()` loads the `Solver/` files listed by
  `dofile("tools/check_solver.lua").SolverFiles(dofile("tests/harness.lua").files())` into a fresh
  `ns` (`loadfile(f)("ForeverQuestPlanner", ns)`) and returns `ns.RouteSolver`; `M.pt(x, y, c)`;
  `M.ctx(extra)` = `RS.Context.New{ clock = function() return 0 end, pause = function() end,
  seed = 12345, maxTime = 30, maxEvals = 40000 }` merged with `extra`; `M.facts(extra)`: player level
  30, xp 0, xpMax 100000, rested 0, maxLevel 60, speed 7, pos (0, 0, 1), `xpTable` of
  `Data/GameData.lua`, settings read from a game session (`tests/computation/support.lua`
  `M.constants()`), an empty world (one zone of levels 1–60), no quest, no step; `extra` merged one
  level deep.
- [X] T004 `Solver/RouteSolver.lua` (first `Solver/` line of the `.toc`): `RouteSolver = {}`,
  `ns.RouteSolver = RouteSolver`, and the module `Context` (`RouteSolver.Context`):
  `Context.New(opts)` (clock, pause, seed, maxTime, maxEvals; `t0 = clock()`, `evals = 0`),
  `Context.Out(ctx)` (true when `evals ≥ maxEvals` or `clock() − t0 ≥ maxTime`), `Context.Count(ctx)`
  (`evals + 1`, then `pause()`), `Context.Random(ctx, n)` (Park-Miller of `Solver.lua:1428-1432`, an
  integer in 1..n). Spec `tests/solver/context_spec.lua` first: the four describes; same seed, same
  sequence; `Out` by evaluations and by time with a fake clock.
- [X] T005 `tools/bench.lua`: load the `Solver/` files after `Solver.lua`, through
  `dofile(root .. "/tools/check_solver.lua").SolverFiles(dofile(root .. "/tests/harness.lua").files())`
  (the `.toc`, research R9); nothing else changes yet.

**Checkpoint**: `tools/test.sh` green; commit `feat(solver): new solver namespace and context`.

---

## Phase 2: Facts and capture (US1, Priority: P1) 🎯 base of every later phase

**Goal**: the game builds the facts of data-model.md and `/fqp dump` saves them, so the maintainer
captures cases in game while the solver is written. **Independent Test**: `/fqp dump` in game, then
`tools/bench.lua <SavedVariables> --facts` prints the facts' counts.

- [X] T006 [P] [US1] Spec `tests/solver/facts_spec.lua` first (game session of
  `tests/computation/support.lua` `M.gameData`): describes `Geo.QuestFacts`, `Geo.Facts`, and
  `FR-002 facts only`, `FR-017 numbers follow the database's objectives`, `FR-018 loot needs a located
  monster`, `FR-019 rank without a level`, `FR-020 database rates when the drop data is empty`,
  `FR-022 profession level at pick-up`, `FR-025 the solver writes no saved data` (Phase 10 adds its
  solver half). Recipes in the appendix.
- [X] T007 [US1] `Geo.lua` fact readings (FR-017–FR-020), in place: `Geo.QuestTargets` gives the i-th
  number of the objectives text to the i-th objective of the database's list, located or not, and 1 to
  a talk or place objective; `Geo.AddItemTarget` makes "loot" only when a dropping monster has a
  located point, else "use an object" when an object holding it is located, else "buy"; the elite flag
  is read from the rank whatever the level (line ~955); `DropRate` reads the database's rates (spec 003
  FR-016 step 2) when Questie's drop data gives no rate for the monster.
- [X] T008 [US1] Update spec 003's checks whose expected values these decisions change (SC-002):
  `tests/computation/objectives_spec.lua` describes of FR-012 (OQ-018), FR-013 (OQ-017), FR-015
  (OQ-019), FR-016 (OQ-020): expected values of spec 004, label `[OQ-0xx]` replaced by `[004 FR-0xx]`.
- [X] T009 [US1] `Planner.lua` `Geo.QuestFacts(task, pos)`: the fact steps of a task (data-model.md
  Facts `steps[i]`), from what `MakeStops` reads, without `work`, `xp`, chosen spot or objective order:
  pick-up places (`Geo.StartPlaces`, one step per place with `place = i`) or the giver's points; one
  objective step per remaining target with `objective = { kind, count, sourceItem, needsSource,
  monsters = { { id, level, rank, rate, n, spawns = Geo.AllSpawns(id) } } }` and `points` (the sampled
  `tg.points`), `escort`; a profession step `{ kind = "skill", skill, need, have, atPickUp, points }`
  with `atPickUp` true for the database's level of a quest not in the log (FR-022); the turn-in with
  the finish points; `instance` on every point inside a dungeon. `MakeStops` stays for the former
  solver until Phase 11.
- [X] T010 [US1] `Problem.lua` `Geo.Facts(pos)`: the facts of data-model.md: `player` (as
  `Pb.Player`), `xpTable` (`Geo.XPNeededTable()`), `settings` (`Pb.Constants`' values and the four
  player settings), `world` (`Pb.World` live), `quests[id]` (title, qLevel and baseXP of `QDB.xp`, xpNow
  for a log quest, reqLevel, inLog, complete, `prereq = { all, any }` from `QuestPrereqs` kept to the
  list, `exclusive` from `exclusiveTo` kept to the list), `steps` (each task of `Geo.CustomPlanSteps`'
  list through `Geo.QuestFacts`, the service step first), `rules` (`Geo.ApplyNearFirst`'s and the
  service's as index pairs), `ban`, `unplanned` (the game's reasons of spec 003 FR-008). The "Not here"
  marks are handled by `Geo.StartPlaces` before the solver (FR-025).
- [X] T011 [US1] `Problem.lua` `Geo.BenchDump`: saves `facts = Geo.Facts(pos)` beside the former
  fields (contracts/capture.md, FR-028). `Migrations.lua`: capture step 1 (version 2 → 3) changes nothing (a
  capture of version 2 has no facts); its test in `tests/test_migrations.lua`. `tools/bench.lua`
  `--facts`: prints the counts of quests, steps, points, spawns, or "captured before facts".
  `facts_spec.lua` `describe("FR-028 the capture holds the facts")`: `Geo.BenchDump` in a session saves
  `facts` with the steps of `Geo.Facts`.
- [X] T012 [US1] Maintainer, in game (quickstart step 2): `tools/install.sh`, three lists (5, 12 and 20
  quests, one with a dungeon, one with a teleport ready), `/fqp dump` each, then
  `lua5.1 tools/bench.lua <SavedVariables> --char <name> --save <case>`: new `tools/cases/` files.

**Checkpoint**: commit `feat(roadbook): capture the facts of the list`; cases committed by the
maintainer's agreement.

---

## Phase 3: XP and levels (US5, Priority: P2; needed by Phases 6–9)

**Goal**: every XP figure from facts, rested bonus shown, Forever fractions. **Independent Test**:
`tests/solver/xp_spec.lua`.

- [X] T013 [P] [US5] Spec `tests/solver/xp_spec.lua` first: describes of T014 and `FR-023 rested XP
  shown and counted`, `FR-030 Forever's quest XP fractions`; spec 003's FR-031–FR-033 values reused
  (`XP.Mob(30, 25, false) = 113`, `XP.Mob(30, 22, false) = 0`).
- [X] T014 [US5] `Solver/XP.lua`: `XP.Mob(clevel, mlevel, elite)` (carried from `S.MobXP`);
  `XP.Quest(qLevel, base, level, maxLevel)` (from `S.QuestXP`, fractions of FR-030:
  `m = 2 × (qLevel − level) + 20`, clamped to 5..10, × base / 10, then the rounding of spec 003 FR-032;
  0 at the maximum level); `XP.TurnIn(quest, level, current, maxLevel)` (from `S.TurnInXP`: the game's
  `xpNow` scaled by `XP.Quest` at `level` / at `current`, spec 003 FR-032); `XP.Needed(xpTable, level,
  base)` and `XP.LevelUp(state, gain, xpTable, maxLevel)` (from `Needed` and `S.LevelUp`, spec 003
  FR-033); `XP.Step(state, kind, raw)` → `xp, state`: objective and monster XP doubled while rested
  lasts (`min(rested, raw)`), quest XP never (FR-023); `XP.Reach(facts, without)` (from
  `S.LevelReach`, `Solver.lua:605-641`: per quest, the highest level reached when every other quest not
  leading to it is done first).

**Checkpoint**: commit `feat(solver): XP and levels`.

---

## Phase 4: Travel (US3, Priority: P1)

**Goal**: walks, danger per piece, network. **Independent Test**: `walk_spec.lua`, `network_spec.lua`.

- [X] T015 [P] [US3] Specs first: `tests/solver/world_spec.lua`, `tests/solver/walk_spec.lua` (with
  `FR-011 every piece checked for danger`, `FR-012 only dangerous pieces slowed`),
  `tests/solver/network_spec.lua`; spec 003's FR-020–FR-026 values reused for kept behaviour.
- [X] T016 [US3] `Solver/World.lua`: `World.Dist(a, b)` (from `S.Dist`); `World.Build(world)` (from
  `S.World` and `DecodeGrid`); `World.ZoneId(W, p)`; `World.ShortestPaths(D, nxt, n)` (Floyd-Warshall,
  from `ShortestPaths`); `World.PassGraph(W, c)` (from `S.PassGraph`).
- [X] T017 [US3] `Solver/Walk.lua`: `Walk.Way(W, a, b)` (from `S.WalkWay`); `Walk.Pieces(W, a, b)`
  (straight pieces of the way with their length; from `WalkShape` without the 300 yd threshold);
  `Walk.Dangerous(W, piece, level, k)`: the minimum zone level at 0, 25, 50, 75, 100 % of the piece
  exceeds `level + DANGER_MARGIN` (FR-011); `Walk.Length(W, a, b, k)`: the walk's length, × 1.35
  straight or × 1.2 through passes (spec 003 FR-020); `Walk.Cost(W, a, b, speed, level, k)`:
  Σ piece length × (DANGER_FACTOR when dangerous, else 1) / speed, ∞ across continents, cached in
  `W.walkCache` by (a, b, speed, level) (FR-012).
- [X] T018 [US3] `Solver/Network.lua`: `Network.Near(a, b, r)`, `Network.BanKey(ban)`,
  `Network.KnownKey(known)`, `Network.FlightDists(W, from, known)` (Dijkstra), `Network.Build(W, known,
  speed, ban)`, `Network.Paths(W, net, level)`, `Network.NearHubs(W, net, p)`, `Network.Route(W, a, b,
  net, level)`, `Network.Travel(W, net, level, a, b)`, `Network.KnownStart(facts)` (carried from the
  same names of `Solver.lua:224-438`, `NearHubs` from the local); `Network.Legs(W, net, level, a, b)`:
  the boarding legs `{ mode, from, to, fromName, toName }` of a route (from `Geo.Boardings`,
  `Route.lua:62`).

**Checkpoint**: commit `feat(solver): travel`.

---

## Phase 5: Time on the spot (US4, Priority: P1)

**Goal**: spots, loot weighting, every step's time on the spot, point chosen by travel time.
**Independent Test**: `spots_spec.lua`, `objectives_spec.lua`.

- [X] T019 [P] [US4] Specs first: `tests/solver/spots_spec.lua`, `tests/solver/objectives_spec.lua`
  (with `FR-013 escort walks the travel model`, `FR-014 point chosen by travel time`, `FR-016 one set
  of monsters for level, rank and rate`, `FR-019 an elite of unknown level timed as an elite`,
  `FR-021 escort with several places`); spec 003's FR-024 and FR-027–FR-030 values reused.
- [X] T020 [US4] `Solver/Spots.lua`: `Spots.Build(monsters)` (from `Geo.Spots`, `Planner.lua:295`:
  groups within 100 yd of their centre, ≥ 3 spawns, the spawn nearest the centre, sorted by size);
  `Spots.Factor(spot, kills)` (from `Geo.SpotFactor`, `Planner.lua:343`); `Spots.Candidates(step)`:
  the 8 most populated spots when there are any, else the step's sampled points (research R6).
- [X] T021 [US4] `Solver/Objectives.lua`: `Objectives.Monsters(objective)` → level (rounded mean
  weighted by `n`), elite share, rate (weighted by `n`), over the monsters with a known rate and a point
  (FR-016; the level of all when no rate is known); `Objectives.PerUnit(objective, settings)` (spec 003
  FR-028; time per monster = (1 − share) × MOB_TIME + share × ELITE_MOB_TIME, an elite of unknown level
  counting as elite, FR-019); `Objectives.Escort(W, a, b, speed, k)` = max(0, d / 2.5 − d / speed) + 90
  with `d = Walk.Length` (FR-013); `Objectives.OnSpot(P, step, point, from)`: the time on the spot of
  every kind (spec 003 FR-027–FR-030, × `Spots.Factor` at a spot; an escort timed on its turn-in when
  spec 003 FR-029 says so or with several places, FR-021); `Objectives.Choose(P, net, level, from,
  step)`: the candidate of `Spots.Candidates` with the least travel (`Network.Travel`) + time on the
  spot, the first on a tie (FR-014); `Objectives.XP(P, step, level)` → raw XP of an objective
  (kills × the weighted `XP.Mob`, FR-016) or of a turn-in (`XP.TurnIn`).

**Checkpoint**: commit `feat(solver): time on the spot`.

---

## Phase 6: Mandatory rules (US2, Priority: P1)

**Goal**: rules, dungeon visits, left-out quests. **Independent Test**: `order_spec.lua`.

- [X] T022 [P] [US2] Spec first `tests/solver/order_spec.lua`: describes of T023 and `FR-006 required
  level mandatory`, `FR-007 follow-ups of a left-out quest`, `FR-008 one of the "one of" prerequisites`,
  `FR-009 exclusive quests`, `FR-010 a quest's order holds in dungeon visits`, `FR-015 objectives free
  between pick-up and turn-in`; spec 003's FR-035, FR-037–FR-039 values reused.
- [X] T023 [US2] `Solver/Order.lua`: `Order.LeftOut(facts)` → kept quest ids and `leftOut` entries,
  in this order: exclusive quests, the first in the list kept (`excluded`, FR-009); required level not
  reached by `XP.Reach` (`level`, need, reach; FR-006); follow-ups of a left-out quest (`needs`, FR-007),
  repeated until stable. `Order.Visits(steps, quests)` (from `Geo.GroupDungeons`, `Custom.lua:540`: one
  visit per dungeon and wave; a quest's pick-up, objectives and turn-in keep their order across visits
  and outside, FR-010). `Order.Rules(P)`: `pred` (all of) and `anyOf` lists: every pick-up place before
  the quest's other steps, every step before its turn-in; a source item before its users; an escort
  glued to its single pick-up (spec 003 FR-037, FR-021); each `all` prerequisite's turn-in before the
  follow-up's pick-ups and one `anyOf` group per `any` list (FR-008); a profession step before the
  pick-up when `atPickUp` (FR-022), else before the turn-in; the facts' `rules`; a rule closing a cycle
  dropped with an `order` warning on its quest (carried from `S.Rules`). No order among objectives
  (FR-015). `Order.Range(rules, s, pos, n)` (from `ListRange`). `Order.Valid(P, route)`: every `pred`
  and every `anyOf` group met (from `S.ValidCustom`).

**Checkpoint**: commit `feat(solver): mandatory rules`.

---

## Phase 7: Teleports and binds (US6, Priority: P2)

- [X] T024 [P] [US6] Spec first `tests/solver/recall_spec.lua`; spec 003's FR-042–FR-044 values.
- [X] T025 [US6] `Solver/Recall.lua`: `Recall.Pool(src)` (from `ChargePool`), `Recall.Add(P, route,
  base)` (from `S.AddRecalls`), `Recall.Bind(P)`: the bind point and the teleports' arrivals of the
  facts (spec 003 FR-043).

**Checkpoint**: commit `feat(solver): teleports and binds`.

---

## Phase 8: Simulation (US1, Priority: P1)

**Goal**: a route's times, waits, XP, levels and feasibility. **Independent Test**:
`simulate_spec.lua`; then the speed measured (T030).

- [X] T026 [P] [US1] Spec first `tests/solver/simulate_spec.lua`: describes of T027 and `FR-004 each
  step's times and the total`, `FR-005 the value is the total time, no penalty`; US1 scenario 2
  (120 + 10 + 40 + 30 = 200).
- [X] T027 [US1] `Solver/Simulate.lua`: `Simulate.Evaluate(P, route, ctx)` (from `S.Evaluate`,
  `Solver.lua:516-597`): for each step, the point by `Objectives.Choose`, `travel` (`Network.Travel`,
  network updated by flight masters activated), `wait` (teleports), `onSpot`, `endAt`, `xp` by
  `XP.Step`, `level`, `legs`; `feasible` false when a pick-up comes below its required level (FR-006)
  or `Order.Valid` fails; `Context.Count(ctx)`. `Simulate.Run(P, core, ctx)` (from `S.Simulate`: up to 4
  passes removing impossible teleports). `Simulate.Value(res)` = `res.total`, or `math.huge` when not
  feasible (FR-005).
- [X] T028 [US1] `Solver/Plan.lua` (first part): `Plan.Prepare(facts)` → the prepared problem: world
  built, kept quests and `leftOut` (`Order.LeftOut`), steps and visits (`Order.Visits`), rules
  (`Order.Rules`), monsters' spots (`Spots.Build`), start network (`Network.Build`). Spec
  `tests/solver/plan_spec.lua` first (describe `Plan.Prepare`).
- [X] T029 [US1] `tools/bench.lua --compare` (contracts/capture.md): on a capture with facts and the
  former problem: the former solver's route, its order mapped to the facts' steps by (quest id, kind,
  place or objective index; an unmapped step reported), evaluated by `Simulate.Run`; prints that total,
  and in Phase 9 the new route's (`Plan.Run`) beside it (SC-004).
- [X] T030 [US1] `Problem.lua` `Geo.BenchDump`: with a list, also records `measure` = evaluations of
  `Simulate.Evaluate` on the list's order repeated for 30 s in the computation's coroutine
  (`Geo.RunSliced`, the game's context); `tools/bench.lua --facts` prints evaluations per second.
  Maintainer, in game: a list of 20 quests, `/fqp dump`; the figure in `research.md` R11 (SC-006).

**Checkpoint**: commit `feat(solver): simulation`.

---

## Phase 9: Search (US8, Priority: P1)

**Goal**: the shortest feasible route within 30 s. **Independent Test**: `search_spec.lua`,
`quality_spec.lua`, `--compare` on the new cases.

- [X] T031 [P] [US8] Spec first `tests/solver/search_spec.lua`: describes of T032–T034 and
  `FR-024 nearby flight masters, the accepted exception`, `FR-026 every part checks the limit`; spec 003's
  FR-045, FR-047, FR-048 values for kept behaviour; US8 scenario 3 (50 min / 9 000 XP wins).
- [X] T032 [US8] `Solver/Search.lua` construction: `Search.New(P, ctx)` (from `NewSearch`),
  `Search.Try(X, route)` (from `S.SearchTry`, 10⁻⁶), `Search.QuickTravel(P, a, b)`,
  `Search.Noisy(v, ctx, noise)`, `Search.CheapestSlot(P, r, s, lo, hi, glued, ctx, noise)`,
  `Search.Construct(X, noise)` (from `S.BuildCustom`): a step goes to the cheapest slot allowed by
  `Order.Range` whose simulation is feasible, trying slots in cost order (research R4); a step with no
  feasible slot leaves its quest out with `order` (FR-010). Construction always completes (FR-026).
- [X] T033 [US8] `Solver/Search.lua` moves: `Search.MoveRelocate`, `Search.TryRemovals`,
  `Search.WithoutExtra`, `Search.MoveRemoveExtras`, `Search.UnknownFlightMasters`,
  `Search.FlightPathStep`, `Search.FlightDetours`, `Search.MoveFlightMasters`, `Search.MoveBinds`,
  `Search.Local(X)` (from the same names of `Solver.lua:1513-1742`; no spot move: the point is chosen
  at evaluation, FR-014); every loop checks `Context.Out` (FR-026).
- [X] T034 [US8] `Solver/Search.lua` rebuild and finish: `Search.RouteQuests`, `Search.Without(P,
  route, drop)` (from `WithoutGroups` and `S.WithoutQuests`), `Search.Rebuild(X)` (from
  `S.DestroyAndRebuild`), `Search.NearbyFlightMasters(X)` (from `S.AddNearbyFlightMasters`, checking
  `Context.Out` before each insertion, FR-024, FR-026), `Search.Run(P, ctx)` (from `S.Optimize`, custom
  only: construct, local, rebuild rounds, nearby flight masters).
- [X] T035 [US1] `Solver/Plan.lua`: `Plan.Run(facts, ctx)` → Result of data-model.md (route, total,
  totals, `leftOut`, `warnings`, `stats`); `Plan.Travel`, `Plan.Legs`, `Plan.Network`, `Plan.QuestXP`,
  `Plan.LevelReach` (contracts/route-solver.md). Spec `plan_spec.lua`: their describes, US1 scenarios 1,
  3, 4 (same facts and evaluations, same route); `describe("FR-001 spec 003's rules kept")`: `Plan.Run`
  on spec 003's US1 scenario 1 (3 of 10 killed → kill 7, turn in) and US6 scenario 1 (same route
  twice); `describe("FR-003 one source")`: `Plan.Travel` equals the travel of the same leg in a
  `Plan.Run` route, `Plan.QuestXP` equals `XP.Quest`.
- [X] T036 [P] [US8] `tests/solver/quality_spec.lua`: `describe("SC-003 small lists are optimal")`:
  100 lists of 1 to 3 quests generated with a fixed seed (points on one continent, no network); the
  route of `Plan.Run` (40 000 evaluations) equals the least total of every order `Order.Valid` allows.
- [X] T037 [US8] Bench on the new cases: `tools/bench.lua tools/cases/<case>.lua --compare --evals 16000`
  (the budget of 30 s in game, research R11) for each case of T012 and T030: no rule broken by the new route; total ≤ 1.02 × the former route's order
  evaluated by the new solver (T029, SC-004). A miss goes back to the maintainer (tuning the values of `Search.New` or a
  plan change), never silently.

**Checkpoint**: commit `feat(solver): search`.

---

## Phase 10: Steps on the spot first, services, skipped transport (US7, Priority: P2)

- [X] T038 [US7] `tests/solver/plan_spec.lua`: `FR-025 the solver writes no saved data`: `Plan.Run` on
  facts frozen with a metatable raising on any write (facts and settings) succeeds; the near-first
  rules and the service first (facts `rules`) hold in the route; the ban of spec 003 FR-026 applies on
  the first leg.

**Checkpoint**: commit `test(solver): kept behaviour of the list`.

---

## Phase 11: The switch (US9, Priority: P1)

**Goal**: one solver in the game. **Independent Test**: quickstart step 5.

- [X] T039 [US9] `Route.lua`: `Geo.Solve(facts)` runs `RouteSolver.Plan.Run` with
  `Context.New{ clock = function() return debugprofilestop() / 1000 end, pause = Geo.Yield, seed = 12345,
  maxTime = K.PLAN_TIME, maxEvals = 40000 }`; `Geo.FromSolver` reads the Result (`endAt` → `at`, `xp`,
  `level`, `legs`, added steps); `Geo.LegSteps` uses `Plan.Legs`; `Geo.Boardings` deleted. The game's steps
  are built from the Result only, by `Geo.GameStep(entry, tasks)` (`tasks`: the tasks of `Geo.CustomTask`
  by quest id, without steps): `at` from `endAt`, `work` from `onSpot`, `xp`, `p` from the point chosen;
  `r` the task's remaining target of the objective index, `search` from the place index, `spot.n` from the
  hunting spot chosen; a dungeon visit gives the `dungeon` step with its members built the same way; a
  teleport `Geo.RecallStep`, a bind the bind step, a flight master `Geo.FlightMasterStep` (the facts'
  `world.fms` entries carry `id`). Test `tests/test_roadbook_solve.lua`: a Result of each kind of step
  gives the game step that `Geo.SerializeStep` saves.
- [X] T040 [US9] `Custom.lua`: `Geo.PlanCustom` builds `Geo.Facts`; `Geo.ListRoute` turns `leftOut`
  codes into the texts of contracts/route-solver.md (`L[...]`) in `unplanned`, `order` warnings into
  `orderWarn`; `levelWarn` no longer set; `Geo.GroupDungeons`, `Geo.CustomConstraints`, the local
  `ObjectiveOrder` deleted (now `Order`); the chain check uses `Plan.LevelReach`. `Locales/Locales.lua`
  and `Locales/frFR.lua`: the four new texts ("niveau %d requis pour la prendre (au plus %d atteint)",
  "nécessite %s", "exclue par %s", "règles d'ordre impossibles à respecter").
  Steps on the spot first (spec 003 FR-041), one source of order rules: `Geo.ApplyNearFirst(P, near)`
  works on the placed steps of `Plan.Prepare(facts)` and their rules `P.rules` (pred, glue), keeps
  `Geo.StepsReachable`, and returns the facts' rules `{ i, j }` (a visit: its members' fact indices);
  `Pb.NearRules` deleted. `Roadbook.lua` `CP.RouteRules(route, todo)` builds facts from the steps to come
  (kind, quest, objective kind and source item, `afterSource`, escort, glue, points with their instance,
  prerequisites of `AllPrereqs` kept to these quests) and returns the pred and glue of
  `Order.Visits` / `Order.Rules` over the route's steps. Test `tests/test_near_first.lua`
  `describe("one source of order rules")`: on the same quests, `CP.RouteRules` gives the rules of
  `Plan.Prepare`.
  A step's identity, one for the facts, the saved Roadbook and the following: `Geo.MakeStepKey(kind, id,
  tg, place)` = kind, quest, the target's reference (`QuestTargets` gives each target `ref`: the type and
  QuestieDB id of its NPC, object or item; the trigger of an explored area), and for a place where the
  quest giver may stand, that point; fact steps carry it in `key`, `Geo.GameStep` sets `st.key` (saved,
  `STEP_FIELDS`); `Geo.StepKey(st)` returns `st.key`; `Geo.FactKey` deleted.
- [X] T041 [US9] `Planner.lua`: `MakeStops`, `Geo.ObjectiveXP`, `Geo.BestSpot`, `Geo.Spots`,
  `Geo.SpotFactor`, the `Geo.MobXP` alias, `UnitTime` and `Geo.KillsPerItem` / `Geo.MobTime`
  (`Geo.lua`) deleted; `Geo.CustomTask` no longer calls `MakeStops`.
- [X] T042 [US9] `Problem.lua`: `Geo.Problem`, `Pb.Spots`, `Pb.Step`, `Pb.Custom`, `Pb.Capture`,
  `Pb.Run`, `Pb.Baselines` deleted; `Geo.World` / `Geo.Net` use `RouteSolver.World.Build` /
  `Plan.Network`; `Geo.BenchDump` saves the facts only.
- [X] T043 [P] [US9] `Services.lua` `Geo.NearestService` → `Plan.Travel`; `QuestData.lua` `DBXP` →
  `Plan.QuestXP`; `Geo.lua` `Dist` → `RouteSolver.World.Dist`, `Geo.WalkWay` → `RouteSolver.Walk.Way`,
  `RouteText` → `Network.Route` / `Walk.Cost` (FR-003).
- [X] T044 [US9] Delete `Solver.lua` (and its `.toc` line) and `tests/test_solver.lua`; `tools/bench.lua`
  runs the new solver only (`--compare` removed); `tools/bench_compare.sh` unchanged (compares with a
  revision). `grep -n "ns.Solver\b\|Solver\.[A-Z]" *.lua UI/*.lua tools/*.lua` gives nothing (FR-027,
  SC-007). `tests/solver/switch_spec.lua` `describe("FR-027 one solver")`: no `Solver.lua` line in the
  `.toc`, no `ns.Solver` in the `.toc`'s files (read as text).
- [X] T045 [US9] `Migrations.lua` settings step 1 (version 1 → 2): removes `levelWarn` from the tasks
  of every character's saved Roadbook; its test in `tests/test_migrations.lua` (FR-029, research R8).
  `switch_spec.lua` `describe("FR-029 saved Roadbooks of 0.1.1 kept")`: a 0.1.1 saved Roadbook with
  `levelWarn` migrated by `Migrations.Run("settings", …)`: same steps, no `levelWarn`.
  `RoadbookStore.lua` `TASK_FIELDS` without `levelWarn`; `RoadbookPanel.lua:98` warning removed. A step
  saved by 0.1.1 has no `key` (the migration has no game data to rebuild it): it matches no request of
  steps on the spot first until the Roadbook is computed again; the test checks it is kept.
- [X] T046 [US9] Repoint spec 003's checks (`tests/computation/`) at the new solver with the mapping of
  the appendix: `support.lua` `M.solver()` returns `ns.RouteSolver`, `M.problem` builds facts and
  `Plan.Prepare`; they then check FR-001 (the kept rules). Call sites changed only (SC-002); expected
  values changed only for the describes of spec 003's requirements changed by Decisions (FR-018,
  FR-019, FR-022, FR-029, FR-032, FR-034–FR-038, FR-040, FR-045–FR-049), their labels `[OQ-0xx]` /
  `[KD-00x]` replaced by `[004 FR-0xx]`.
- [X] T047 [US9] `CLAUDE.md`: the file table's `Solver.lua` row replaced by a `Solver/` row (modules of
  plan.md); `Planner.lua`, `Problem.lua`, `Custom.lua`, `Route.lua` rows without the deleted functions.
  `README.md`: a quest below its required level is no longer planned (with the reason), rested XP shown.
- [ ] T048 [US9] Maintainer, in game (quickstart step 5): a character with a list and Roadbook saved by
  0.1.1; the list of 20 quests within 30 s (SC-005); a quest above the level reachable left out with
  its reason.

**Checkpoint**: commit `feat(roadbook): plan the Roadbook with the new solver`.

---

## Phase 12: Polish & Cross-Cutting Concerns

- [X] T049 `tests/solver/coverage_spec.lua`: `describe("FR coverage of spec 004")`, asserting
  `Coverage.Missing("specs/004-solver-rewrite/spec.md", "tests/solver")` is `{}`; then `tools/test.sh`
  green: both coverage checks (specs 003 and 004), `tools/check_solver.lua` static and coverage.
- [X] T050 `tools/bench_compare.sh` (against `main`): every run has a result and the service first;
  the differences, expected from the new solver, are listed in the report of T052.
- [ ] T051 `git status` shows only the files of this feature; `docs/solver/` untracked.
- [ ] T052 Report to the maintainer (in French): checks, cases compared, the routes per second in game;
  then on request `chore(release): 0.2.0` (`## Version` of `ForeverQuestPlanner.toc`), merge
  `--no-ff`, annotated tag `v0.2.0`, push.
- [ ] T053 With the maintainer's agreement, after spec 004 is committed: delete `docs/solver/`.

---

## Dependencies & Execution Order

Phase 1 → Phase 2 → Phases 3 and 4 (parallel) → Phase 5 (needs 3, 4) → Phase 6 (needs 3) → Phase 7
(needs 4) → Phase 8 (needs 3–7) → Phase 9 → Phase 10 → Phase 11 (needs T012's cases and T030's
measure) → Phase 12. Within a phase, the spec task first.

## Parallel Example

Phases 3 and 4: T013 and T015 together, then T014 and T016–T018.

## Implementation Strategy

Base first (Phases 1–2), so that the maintainer's captures (T012) and the measure (T030) come early.
Each module is complete with its describes before the next phase; `check_solver.lua` keeps coverage
at 100 %. The player gets the feature at Phase 11 only, released as 0.2.0.

---

## Appendix: Recipes

### `tests/solver/facts_spec.lua` (T006)

- FR-002: `Geo.Facts` of a session with one quest to pick up and one in the log: no `work`, `xp`, `spot`
  in any step; every objective has `monsters` with `level`, `rank`, `rate`, `n`, `spawns`.
- FR-017: objectives "Kill 8 wolves and 5 bears", wolves (first) not located: the bears' step counts 5.
- FR-018: an item dropped by a monster without a located point and held by a located object: "use".
- FR-019: a monster of rank 1 with no level: `rank = 1`, level nil.
- FR-020: Questie's drop data loaded, empty for the monster, the database's correction 30: rate 30.
- FR-022: a quest to pick up with `requiredSkill` (skill 197, 150) and the character at 120: a skill
  step with `atPickUp = true`, `need = 150`, `have = 120`.
- FR-025: `Geo.Facts` with every place of a quest marked "Not here": every place present, the marks
  erased before `Geo.Facts` returns (spec 003 FR-006).

### `tests/solver/xp_spec.lua` (T013)

- FR-030: `XP.Quest(20, 1000, 25)` = 1000; `(20, 1000, 26)` = 800; `(20, 1000, 27)` = 600;
  `(20, 1000, 28)` = 500; `(20, 1000, 30)` = 500; `(20, 1000, 60, 60)` = 0.
- FR-023: rested 1000, a kill objective of 600 raw: `XP.Step` gives 1200, rested left 400; a turn-in of
  600 with rested 1000: 600, rested unchanged.

### `tests/solver/walk_spec.lua` (T015)

- FR-011: a walk of pieces of 200 yd through passes, the second piece's middle in a zone of level 35, the
  character 30, margin 2: `Walk.Dangerous` true for that piece.
- FR-012: two straight pieces of 500 yd, the second dangerous, speed 7: cost = (500 + 500 × 1.5) × 1.35
  / 7 when straight (× 1.35 applies to the length); the safe walk × 1.25.

### `tests/solver/objectives_spec.lua` (T019)

- FR-013: escort from a to b through one pass, straight 300 yd, through the pass 400 yd: d = 400 × 1.2 =
  480, speed 7: max(0, 480 / 2.5 − 480 / 7) + 90 = 192 − 68.571 + 90 = 213.429.
- FR-014: two candidates, A 100 yd (onSpot 300) and B 400 yd (onSpot 100), speed 7, × 1.35: A = 19.29 +
  300, B = 77.14 + 100: B chosen.
- FR-016: a normal monster (level 20, rate 50, n 30) and an elite (level 22, rate 20, n 10): level
  round((20 × 30 + 22 × 10) / 40) = 21 (20.5 → 21), share 0.25, rate 42.5.
- FR-019: an elite of unknown level: time per monster ELITE_MOB_TIME 75, XP 0.
- FR-021: an escort with two pick-up places: glued after the last place, timed as with one place.

### `tests/solver/order_spec.lua` (T022)

- FR-006: level 30, xpTable level 30 → 31: 1000; quest A gives 1200 (no requirement), quest B requires 31:
  B after A; with A giving 500: B left out `level`, need 31, reach 30.
- FR-007: C follows B (prerequisite all): C left out `needs` B.
- FR-008: D with `any = { A, E }`, both in the list: valid when A's turn-in precedes D's pick-up, E's after.
- FR-009: F and G exclusive, F first in the list: G left out `excluded` F.
- FR-010: H picked up and turned in inside dungeon 1, an objective outside: the turn-in after it (in a
  later visit or outside).
- FR-015: a quest with buy, kill, kill: every order of the three between pick-up and turn-in valid.

### `tests/solver/simulate_spec.lua` (T026)

- FR-004: route start → obj (travel 120, onSpot 10) → hearth (ready in 40, cast 30): total 200, the
  steps' `endAt` 130, 200; `wait` 40.
- FR-005: a route with a pick-up below its level: `feasible` false, `Simulate.Value` = `math.huge`.

### `tests/solver/search_spec.lua` (T031)

- FR-024: setting on, one unknown flight master within 500 yd: in the route even when longer; with a
  clock at the limit before the final pass, the pass returns at once.
- FR-026: a fake clock advancing 1 s per evaluation, maxTime 30: `stats.evals` ≤ 31 whatever the phase.

### Mapping of spec 003's checks (T046)

| Former | New |
|---|---|
| `M.solver()` → `ns.Solver` (`Solver.lua`) | `ns.RouteSolver` (`tests/solver/support.lua`) |
| `S.MobXP`, `S.QuestXP`, `S.TurnInXP`, `S.LevelUp` | `XP.Mob`, `XP.Quest`, `XP.TurnIn`, `XP.LevelUp` |
| `S.World`, `S.WalkWay`, `S.WalkCost`, `S.Route`, `S.Travel`, `S.Network` | `World.Build`, `Walk.Way`, `Walk.Cost`, `Network.Route`, `Network.Travel`, `Network.Build` |
| `S.Evaluate`, `S.Simulate`, `S.Objective` | `Simulate.Evaluate`, `Simulate.Run`, `Simulate.Value` |
| `S.Optimize(P, "custom", o)` | `Plan.Run(facts, M.ctx(o))` |
| `S.Construct`, `S.LocalSearch`, `S.DestroyAndRebuild`, `S.AddNearbyFlightMasters`, `S.Move*` | `Search.Construct`, `Search.Local`, `Search.Rebuild`, `Search.NearbyFlightMasters`, `Search.Move*` |
| `S.OPT.*` | `Search` values of `Search.New` (same numbers) |
| `Geo.BestSpot`, `Geo.Spots`, `Geo.SpotFactor`, `Geo.ObjectiveXP` | `Objectives.Choose`, `Spots.Build`, `Spots.Factor`, `Objectives.XP` |
| `Geo.CustomPlanSteps` + `Geo.Problem` | `Geo.Facts` + `Plan.Prepare` |
