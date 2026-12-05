---
description: "Tasks of feature 003: Roadbook computation (characterisation checks)"
---

# Tasks: Roadbook computation

**Input**: Design documents from `specs/003-roadbook-computation/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/requirement-checks.md,
quickstart.md

**Tests**: this feature is the tests (SC-002). No game code changes; `tools/test.sh` and
`tools/bench_compare.sh` pass at the end.

**Organization**: by user story; Setup and Foundational first. Each spec file belongs to one story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (a different file, no dependency on an unfinished task). The first task of
  each spec file is marked [P]; the next tasks of the same file follow it.
- **[Story]**: US1–US6 of spec.md.

## Path Conventions

- Paths are relative to the repository root; files as in `plan.md` Project Structure.
- Each spec starts with `local M = dofile("tests/computation/support.lua")`.
- One `describe("FR-0xx <short statement>[ [OQ-0xx]…]")` per requirement, with its `it`s, following its
  recipe in the appendix. Labels as given in the task.
- Messages through `ns.L[...]` (the harness runs in frFR); floats with `assert.near(x, expected, 1e-9)`;
  never `H.checker` (its `finish()` calls `os.exit`).
- 120 columns, no luacheck directive, English. A describe may cite an existing check
  (`-- also tests/test_x.lua: "…"`).
- The specs run in the test image only (`tools/test.sh`; busted is not installed outside it).

---

## Phase 1: Setup (Shared Infrastructure)

- [X] T001 Correct `specs/003-roadbook-computation/spec.md`: the last sentence of FR-025 becomes "Every step
  has a position; a profession step without a trainer takes the previous step's point."; the edge case "A
  step without a position costs no travel, neither to it nor from it." is removed (`S.Evaluate` fails on a
  step without a point, `Solver.lua` 425)
- [X] T002 Create `tests/computation/support.lua` as in the appendix "support.lua": `M.H`, `M.constants`,
  `M.solver`, `M.pt`, `M.step`, `M.start`, `M.problem`, `M.list`, `M.search`, `M.count`, `M.titles`,
  `M.before`, `M.session`, `M.gameData`, `M.useWorld`, `M.follow`, `M.gameStep`, `M.freeze`, `M.chat`

---

## Phase 2: Foundational (Blocking Prerequisites)

- [X] T003 Create `tests/computation/coverage_spec.lua` as in the appendix "coverage_spec.lua": it fails,
  listing every FR without its describe, until T053; green at T055

**Checkpoint**: support and coverage ready; the story phases can start.

---
## Phase 3: User Story 1 - The route does every quest of the list (Priority: P1) 🎯 MVP

**Goal**: every pick-up, objective, profession step and turn-in left to do is planned once; unplannable
quests are reported.

**Independent Test**: busted on `start_spec.lua`, `contents_spec.lua`, `objectives_spec.lua` green in the test image.

- [X] T004 [P] [US1] `describe("FR-001 needs the position")` in `tests/computation/start_spec.lua` (recipe FR-001)
- [X] T005 [US1] `describe("FR-002 empty list, turned-in quests, nothing located")` in
  `tests/computation/start_spec.lua` (recipe FR-002)
- [X] T006 [US1] `describe("FR-003 log captured just before")` in `tests/computation/start_spec.lua` (recipe FR-003)
- [X] T007 [US1] `describe("FR-004 slices of 15 ms, refused while computing")` in `tests/computation/start_spec.lua`
  (recipe FR-004)
- [X] T008 [P] [US1] `describe("FR-005 the actions left, each once")` in `tests/computation/contents_spec.lua` (recipe
  FR-005)
- [X] T009 [US1] `describe("FR-006 pick-up places [OQ-022]")` in `tests/computation/contents_spec.lua` (recipe FR-006)
- [X] T010 [US1] `describe("FR-007 givers located, item pick-up, turn-in nearest [OQ-011]")` in
  `tests/computation/contents_spec.lua` (recipe FR-007)
- [X] T011 [US1] `describe("FR-008 reasons and warnings")` in `tests/computation/contents_spec.lua` (recipe FR-008)
- [X] T012 [US1] `describe("FR-009 one visit per dungeon, waves")` in `tests/computation/contents_spec.lua` (recipe
  FR-009)
- [X] T013 [US1] `describe("FR-010 service shortcut [OQ-009]")` in `tests/computation/contents_spec.lua` (recipe FR-010)
- [X] T014 [P] [US1] `describe("FR-011 objectives read in order")` in `tests/computation/objectives_spec.lua` (recipe
  FR-011)
- [X] T015 [US1] `describe("FR-012 loot / use an object / buy; at most 6 [OQ-018]")` in
  `tests/computation/objectives_spec.lua` (recipe FR-012)
- [X] T016 [US1] `describe("FR-013 count needed [OQ-017]")` in `tests/computation/objectives_spec.lua` (recipe FR-013)
- [X] T017 [US1] `describe("FR-014 sampling, dungeon entrance")` in `tests/computation/objectives_spec.lua` (recipe
  FR-014)
- [X] T018 [US1] `describe("FR-015 monster level, elite [OQ-005][OQ-019]")` in `tests/computation/objectives_spec.lua`
  (recipe FR-015)
- [X] T019 [US1] `describe("FR-016 drop rate [OQ-005][OQ-020]")` in `tests/computation/objectives_spec.lua` (recipe
  FR-016)
- [X] T020 [US1] `describe("FR-017 escort by text")` in `tests/computation/objectives_spec.lua` (recipe FR-017)
- [X] T021 [US1] `describe("FR-018 objectives ordered at preparation [OQ-016]")` in
  `tests/computation/objectives_spec.lua` (recipe FR-018)
- [X] T022 [US1] `describe("FR-019 raise the profession [OQ-024]")` in `tests/computation/objectives_spec.lua` (recipe
  FR-019)

**Checkpoint**: busted on `start_spec.lua`, `contents_spec.lua`, `objectives_spec.lua` green in the test image.

---

## Phase 4: User Story 2 - Travel takes a realistic time (Priority: P1)

**Goal**: walks, network, bans, teleports, binds and flight masters cost what the spec says.

**Independent Test**: busted on `travel_spec.lua`, `recall_spec.lua` green.

- [X] T023 [P] [US2] `describe("FR-020 walk length")` in `tests/computation/travel_spec.lua` (recipe FR-020)
- [X] T024 [US2] `describe("FR-021 speed [OQ-023]")` in `tests/computation/travel_spec.lua` (recipe FR-021)
- [X] T025 [US2] `describe("FR-022 danger [KD-001][OQ-001]")` in `tests/computation/travel_spec.lua` (recipe FR-022)
- [X] T026 [US2] `describe("FR-023 network")` in `tests/computation/travel_spec.lua` (recipe FR-023)
- [X] T027 [US2] `describe("FR-024 hunting spots [OQ-016]")` in `tests/computation/travel_spec.lua` (recipe FR-024)
- [X] T028 [US2] `describe("FR-025 a leg")` in `tests/computation/travel_spec.lua` (recipe FR-025)
- [X] T029 [US2] `describe("FR-026 skipped transport banned once")` in `tests/computation/travel_spec.lua` (recipe
  FR-026)
- [X] T030 [P] [US2] `describe("FR-042 teleports [OQ-009]")` in `tests/computation/recall_spec.lua` (recipe FR-042)
- [X] T031 [US2] `describe("FR-043 bind point, arrival")` in `tests/computation/recall_spec.lua` (recipe FR-043)
- [X] T032 [US2] `describe("FR-044 binding at an inn")` in `tests/computation/recall_spec.lua` (recipe FR-044)
- [X] T033 [US2] `describe("FR-045 flight masters [OQ-007]")` in `tests/computation/recall_spec.lua` (recipe FR-045)

**Checkpoint**: busted on `travel_spec.lua`, `recall_spec.lua` green.

---

## Phase 5: User Story 3 - Time on the spot follows the objective (Priority: P1)

**Goal**: fixed times, objective times, escort and profession times pinned.

**Independent Test**: busted on `time_spec.lua` green.

- [X] T034 [P] [US3] `describe("FR-027 fixed times")` in `tests/computation/time_spec.lua` (recipe FR-027)
- [X] T035 [US3] `describe("FR-028 time per objective")` in `tests/computation/time_spec.lua` (recipe FR-028)
- [X] T036 [US3] `describe("FR-029 escort time [KD-003][OQ-021]")` in `tests/computation/time_spec.lua` (recipe FR-029)
- [X] T037 [US3] `describe("FR-030 raising a profession")` in `tests/computation/time_spec.lua` (recipe FR-030)

**Checkpoint**: busted on `time_spec.lua` green.

---

## Phase 6: User Story 5 - The order respects the rules of the quests (Priority: P1)

**Goal**: order rules, cycles, level penalty and steps on the spot first pinned.

**Independent Test**: busted on `order_spec.lua` green.

- [X] T038 [P] [US5] `describe("FR-035 pick-up first, turn-in last [OQ-013]")` in `tests/computation/order_spec.lua`
  (recipe FR-035)
- [X] T039 [US5] `describe("FR-036 free and fixed objectives [OQ-002][OQ-003]")` in `tests/computation/order_spec.lua`
  (recipe FR-036)
- [X] T040 [US5] `describe("FR-037 escort bound to its pick-up [OQ-021]")` in `tests/computation/order_spec.lua`
  (recipe FR-037)
- [X] T041 [US5] `describe("FR-038 prerequisites before every pick-up [OQ-012]")` in
  `tests/computation/order_spec.lua` (recipe FR-038)
- [X] T042 [US5] `describe("FR-039 cycle: rule dropped, warning")` in `tests/computation/order_spec.lua` (recipe FR-039)
- [X] T043 [US5] `describe("FR-040 pick-up below its level [KD-002][OQ-008]")` in `tests/computation/order_spec.lua`
  (recipe FR-040)
- [X] T044 [US5] `describe("FR-041 steps on the spot first")` in `tests/computation/order_spec.lua` (recipe FR-041)

**Checkpoint**: busted on `order_spec.lua` green.

---

## Phase 7: User Story 4 - XP and levels along the route (Priority: P2)

**Goal**: monster and quest XP, the XP table, XP at the level reached, what the route shows.

**Independent Test**: busted on `xp_spec.lua`, `after_spec.lua` green.

- [X] T045 [P] [US4] `describe("FR-031 monster XP")` in `tests/computation/xp_spec.lua` (recipe FR-031)
- [X] T046 [US4] `describe("FR-032 quest XP [OQ-025]")` in `tests/computation/xp_spec.lua` (recipe FR-032)
- [X] T047 [US4] `describe("FR-033 XP table")` in `tests/computation/xp_spec.lua` (recipe FR-033)
- [X] T048 [US4] `describe("FR-034 XP at the level reached [OQ-004][OQ-006]")` in `tests/computation/xp_spec.lua`
  (recipe FR-034)
- [X] T049 [P] [US4] `describe("FR-049 XP and total shown [OQ-006]")` in `tests/computation/after_spec.lua` (recipe
  FR-049)
- [X] T050 [US4] `describe("FR-050 steps done kept")` in `tests/computation/after_spec.lua` (recipe FR-050)

**Checkpoint**: busted on `xp_spec.lua`, `after_spec.lua` green.

---

## Phase 8: User Story 6 - The fastest route is searched within a limit (Priority: P2)

**Goal**: route value, search phases, limit and determinism pinned.

**Independent Test**: busted on `search_spec.lua` green.

- [X] T051 [P] [US6] `describe("FR-046 route value")` in `tests/computation/search_spec.lua` (recipe FR-046)
- [X] T052 [US6] `describe("FR-047 search phases [OQ-014]")` in `tests/computation/search_spec.lua` (recipe FR-047)
- [X] T053 [US6] `describe("FR-048 limit and determinism [OQ-007][OQ-015]")` in `tests/computation/search_spec.lua`
  (recipe FR-048)

**Checkpoint**: busted on `search_spec.lua` green.

---

## Phase 9: Polish & Cross-Cutting Concerns

- [X] T054 `CLAUDE.md`: in the testing sentence of the header, add "the Roadbook computation's checks, one per
  requirement of spec 003, in `tests/computation/`"
- [X] T055 `tools/test.sh` green: checks, luacheck, every test, busted with `coverage_spec.lua`
- [X] T056 `tools/bench_compare.sh`: 0 differences with `main` (SC-003)
- [X] T057 `specs/003-roadbook-computation/quickstart.md` steps 3 and 5 done by hand and reverted: the
  coverage spec names a removed FR; a changed `K.PATH_FACTOR` breaks FR-020
- [X] T058 `git status`: only `tests/computation/`, `CLAUDE.md` and `specs/003-roadbook-computation/` changed;
  no game file
- [X] T059 Mark the tasks done in `specs/003-roadbook-computation/tasks.md`; report to the maintainer;
  commits (`docs(spec): …`, `test(computation): …`, no version bump) only on request
- [X] T060 Check that the R8 table of `specs/003-roadbook-computation/research.md` lists the 132 rule ids of
  `docs/solver-rules.md`, each once: the sorted ids of `grep -oE '^- \[.\] \*\*[A-Z]+-[0-9]{2}\*\*'` on the
  inventory equal those of `grep -oE '^\| [A-Z]+-[0-9]{2} \|'` on research.md (SC-004)
- [X] T061 With the maintainer's agreement, after spec 003 is committed and T060 done: delete
  `docs/solver-rules.md` (SC-004); `docs/solver/` stays until the solver-rewrite specification

---

## Dependencies & Execution Order

- T001 → T002 → T003 → the story phases, in any order (they share only `support.lua`).
- Within a spec file, tasks are sequential; different files can be written in parallel.
- Polish (T054–T061) after every story; T061 only after T060, the commit and the maintainer's agreement.

## Parallel Example

```text
After T003: T004 (start_spec), T008 (contents_spec), T014 (objectives_spec), T023 (travel_spec),
T030 (recall_spec), T034 (time_spec), T038 (order_spec), T045 (xp_spec), T049 (after_spec),
T051 (search_spec) can start together.
```

## Implementation Strategy

- MVP: Phases 1–3 (US1), checked in the test image.
- Then each story adds its spec files; `coverage_spec.lua` lists what is left. It stays red until T053:
  before T055, only the checkpoint of each spec file counts.
- No game code changes at any point: a check that fails shows a recipe or spec error, to be brought back
  to the maintainer, never a code change.

---

## Appendix: Recipes

Designed against the code of 0.1.1; almost every expected number was run with `lua5.1`. Level (a): the
solver on a hand-made `M.problem`; (b): the addon with fakes.

### `tests/computation/support.lua`

It is loaded with `dofile("tests/computation/support.lua")` and returns `M`. It uses no busted globals, because
luacheck reads it as plain `lua51`.

| Export | Returns | Taken from |
|---|---|---|
| `M.H` | `dofile("tests/harness.lua")` | — |
| `M.constants()` | `P.k`, cached: on first call `local _, ns = H.session(nil); local P = {}; ns.Problem.Constants(P)` | new |
| `M.solver()` | a fresh `S`: `local n = {}; assert(loadfile("Solver.lua"))("ForeverQuestPlanner", n); return n.Solver` | `test_solver.lua` `Solver()` 5-9 |
| `M.pt(x, y, c)` | `{ c = c or 0, x = x, y = y or 0 }` | TS `pt`, plus continent |
| `M.step(kind, x, extra)`, `M.start()` | solver step `{kind, p = pt(x), work = 0, …extra}`; `step("start", 0)` | TS 13-18 |
| `M.problem(S, extra)` | TS `problem` with `k = M.constants()`, player level 30, xp 0, maxLevel 60, **speed 7**, pos `pt(0)`, `xpNeeded[1..59] = 100000`, `quests = {}`, `world = {}`. `extra.player` is merged into player; other keys replace. Then `P.net0 = S.Network(S.World(P), S.KnownStart(P), speed)`. The world must be complete before the call, since `S.World` caches `P.W` | TS 21-32 |
| `M.list(steps, pred, first)` | `{steps, pred, tasks = {}, first}` with `ci` set | TS 35-38 |
| `M.search(S, P, core, extra)` | TS `search`, plus `W = S.World(P)`, `rand` (the seed-12345 LCG of `NewSearch`), and a real score: `X.res, X.route = S.Simulate(P, core, "custom"); X.score = S.Objective(...)`. TS uses `score = math.huge`, which accepts any change | TS 54-59 |
| `M.count(route, kind)`, `M.titles(core)` | as in TS | TS 40-52 |
| `M.before(file, fn, hooks)` | `hooks[previous file in H.files()] = fn`; returns hooks. Note the previous file of `Roadbook.lua` is `"UI/QuestLogHook.lua"` | TRF 12-16 |
| `M.session(after)` | `H.session(nil, after)` | — |
| `M.gameData()` | `env, ns, log, fake`, with `fake = {quest, npc, item, object, bags, friendly}` | TGD 8-52, below |
| `M.useWorld(ns, world)` | sets `Geo.World` / `Geo.Net` from `ns.Solver.World({k = M.constants(), world = world or {}})` and `S.Network(W, S.KnownStart(P), speed)`; returns W | TGD 125-141 |
| `M.follow()` | the TRF `session()` table: env, ns, Geo, CP, State, log, data, prereqs, pos, setPosKnown, setGeoReady, tick | TRF 7-57 verbatim |
| `M.gameStep(kind, id, x, extra)`, `M.freeze(Geo, …)` | game step `{kind, p, task = {id, title}, work = 1}`; `Geo.Freeze` of a route | TRF 59-73 |
| `M.chat(log, text)` | number of chat lines containing `text` (plain find) | TRF `msgs` |

What `M.gameData()` sets up:
- **QuestData.lua hook:** `ns.QGet = fake[e][id][k]`; `ns.QDB.Quest/Npc/Item/Object = "quest"/"npc"/"item"/"object"`;
  `ns.QDB.dungeonOf = {[500] = 500}`; `ns.QDB.dungeons = {[500] = {"Gouffre", nil, nil, {{12, 50, 50}}}}`;
  `ns.AreaName = "area"..a`; `ns.PlayerSkills = {}, {}, true`.
- **QuestAnalysis.lua hook:** `ns.DBXP = 100`; `ns.GiverText`; `ns.PlayerFaction = "A"`; `ns.NpcFriendly =
  fake.friendly[id]` (nil means unknown, and the vendor is kept).
- **After the session:** `Geo.areaToUi, Geo.parent = {[12] = 12}, {}`; the `CreateVector2D` / `C_Map` fakes, so
  **QuestieDB coordinate × 10 = yards**; `ns.OM.Instances = {}`; `Geo.ItemCount = fake.bags`; and **`Geo.dropDB,
  Geo.drops = false, false`**.
- That last line is required. Otherwise `DropRate` ends up doing arithmetic on a mock, or indexes the nil
  `QDB.lib.Support` outside `Guard`.

### `tests/computation/coverage_spec.lua`

- **Listing files:** `require("lfs").dir("tests/computation")`. lua-filesystem is in the image
  (`tools/docker/Dockerfile`, and busted depends on it). It is not installed locally.
- **Fallback:** `io.popen("ls tests/computation")`, a pattern the project already uses in
  `tools/check_constitution.lua` line 98. I would not use a fixed list: a describe in a new file would be missed.
- **Algorithm:**
  1. Read `specs/003-roadbook-computation/spec.md` with `io.open`/`read("*a")`.
  2. Collect `ids` from `gmatch("%*%*FR%-(%d%d%d)%*%*")`. It must be the bold form, because the text also cites "see
    FR-001" and "(FR-022)". This finds 50 ids today. Assert `#ids > 0`, not 50.
  3. For each `name` ending in `_spec%.lua$` other than `coverage_spec.lua`, collect `described[id]` from
    `gmatch('describe%("(FR%-%d%d%d)[ "]')`.
  4. Build `missing` and `assert.are.same({}, missing)`. Busted then prints the missing ids, which is quickstart step 3.
- The `describe` of the coverage spec itself must not start with "FR-".

### Recipes

Level (a) is the solver on a hand-made `M.problem`. Level (b) is the addon with fakes. Distances are in yards and
times in seconds; floats use `assert.near(…, 1e-9)`.

#### start_spec.lua
- **FR-001 "needs the position"** (b)
  - `M.session({["Route.lua"] = function(n) n.PlayerPos = function() end end})`; `Geo.PlanCustom()` gives `nil`,
    `L["Unknown position (in an instance or map unavailable)."]`, `info.noPosition == true`.
  - Then `t = M.follow()`, list `{{id = 1}}`, `Geo.ServicePending` returns nil, `CP.CurrentFocus` returns nil,
    `CP.Busy` returns false, `env.GetTime` returns 0.
  - Stub `Geo.RequestPlan` to answer `(nil, err, {noPosition = true})`, then `t.setPosKnown(false)` and
    `CP.Recompute(true)`: `State.computePending == true`, `CP.ComputePending()` is true, 1 computation.
  - `t.tick()`: still 1. `setPosKnown(true)`, `tick()`: 2 computations. All confirmed.
- **FR-002 "empty list, turned-in quests, nothing located"** (b)
  - Hook `M.before("Custom.lua")` with `ns.IsCompleted = (id == 2)`, list `{{id = 1}, {id = 2}}`: `#Geo.CustomList()
    == 1` and `#Geo.CustomRec().list == 1`.
  - `M.follow()`, list `{}`, no service: `CP.Recompute(false)` leaves the `RequestPlan` counter at 0 and
    `State.computing == nil`. `GeoReady` must be hooked, and `follow()` does that.
  - TCS hook (`QuestLog.lua`: `LogById` returns `{}`). Stub `CustomList` to `{{id = 1, title = "Q"}}`, `ServiceStep`
    and `AwaitTags` to nothing, `CustomTask` to `nil, L["turn-in NPC not located"]`. `Geo.CustomPlanSteps(pt(0), 30)`
    gives `nil`, `L["No quest of the list can be located."]`, and `unplanned[1].title == "Q"`.
- **FR-003 "log captured just before"** (b)
  - `M.before("Roadbook.lua")` records `"snapshot"` in `ns.Snapshot`; `Geo.RequestPlan` records `"plan"`.
  - `Geo.Recompute(nil, true)` gives order `{"snapshot", "plan"}`.
- **FR-004 "slices of 15 ms, refused while computing"** (b)
  - `env.debugprofilestop` returns a controlled clock; `State.sliceStart = 0`; `State.co = coroutine.create(function()
    Geo.Yield() end)`.
  - Clock 15: the coroutine is `"dead"` after resume. Clock 16: it is `"suspended"`.
  - `State.computing = true`: `CP.RefuseWhileComputing()` is true and `M.chat(log, string.format(L["Computing the
    Roadbook (up to %d s), please wait…"], 30)) == 1`. `Geo.ListLocked()` is true, with the message `L["The Roadbook
    is being computed: its list can be changed when it is ready."]`.
  - This pins the threshold, not real frames.

#### contents_spec.lua
- **FR-005 "the actions left, each once"** (b)
  - Session with `Geo.StartPlaces`, `Geo.BestSpot` and `Geo.IsEscort` stubbed to nil/false.
  - `ns.MakeStops(task, pt(0), 30)`:
    - kind `"do"` with remaining `{tg kill, count 7}`: kinds `obj, turnin`, `stops[1].r.count == 7`.
    - kind `"take"`: `take, obj, turnin`.
    - with `skillNeed`: `take, obj, skill, turnin`.
    - kind `"turnin"`: `turnin` only.
  - The count 7 comes from `ns.RemainingTargets({objectives = {{text = "Wolf: 3/10", have = 3, need = 10}}}, {{kind =
    "kill", name = "Wolf", points = {p}, defaultCount = 6}})`.
- **FR-006 "pick-up places" [OQ-022]** (b, `gameData`)
  - quest 1 `startedBy {{40}, {}, {}}`; npc 40 spawns `{[12] =
    {{10,10},{24,10},{40,10},{55,10},{70,10},{85,10},{100,10},{-1,-1}}}`.
  - Merge: 240 − 100 = 140 < 150, so 24 merges; 850 and 1000 are 150 apart, so they don't.
  - `Geo.StartPlaces(1, pt(1000, 100))` x = `1000 850 700 550 400`: 6 places, capped at 5, nearest first, and `-1`
    left out.
  - `Geo.DismissPlace(1, pt(1000, 100))`: `850 700 550 400 100`.
  - Dismiss all 6: 5 places come back and `Settings().dismissedPlaces[1] == nil`.
  - A single place, or `{{40, 41}}`: nil.
  - `MakeStops(take task id 1)`: 6 stops, `stops[1].search.n == 5`, `stops[6]` is the turn-in.
  - Dismissal marks match within 150 too, so dismiss exact place points.
- **FR-007 "givers located, item pick-up, turn-in nearest" [OQ-011]** (b, `gameData`)
  - npc 40 at coordinate (10,0), object 50 at (20,0), npc 42 at (30,0); item 7 `npcDrops {42}`, item 8 drops nowhere.
  - `ns.StartPoints` x for `{{40},{50},{}}` = `100 200`; for `{{40},{},{7}}` = `300`; for `{{40},{},{8}}` = `100`; for
    `{{},{},{7}}` = `{}` (OQ-011).
  - `MakeStops` with an objective at 4900 and `finish {pt(0), pt(5000)}`: the turn-in is at x 5000.
- **FR-008 "reasons and warnings"** (b, `gameData`)
  - Pre-fill `Geo.targets[id]`, then `Geo.CustomTask({id, title}, pt(0), 30, logById)`. Expected reasons:
    - `finish = {}` gives `L["turn-in NPC not located"]`.
    - `{failed = true}` gives `L["failed: abandon it and pick it up again"]`.
    - log objective `"Thing: 0/5"` with no target gives `L["an objective is not located"]`.
    - `start = {}` gives `L["quest giver not located"]`.
    - `Geo.SkillNeed` stubbed to `{need = 50, have = 20, name = "Minage"}` and `{complete = true}` gives
      `string.format(L["%s %d required to turn in (you: %d)"], "Minage", 50, 20)`.
  - Warnings: one unmatched log objective plus one matched gives `task.warn == L[…not located]`; a quest to pick up
    with `missing = 1` gives the same.
  - Internal error: TCS pattern, `unplanned[1].reason` contains the error text.
- **FR-009 "one visit per dungeon, waves"** (b)
  - Task A `{take(0), obj(100, instance "G"), turnin(200)}`; task B with `pres {A}` and an obj inside "G".
  - `Geo.GroupDungeons({A, B})` gives 2 visits, because A goes inside and is turned in outside.
  - Without `pres`: 1 visit, `D.p == first member.p`, `D.work == 3600`, `A.order == {take, D, turnin}`.
- **FR-010 "service shortcut" [OQ-009]**
  - (b) `Settings().service = {kind = "vendor", name = "V", p = pt(10)}`: `Geo.ServiceStep().kind == "service"` and
    `.work == 60`.
  - (a) `list({step("service", 1000, {work = 60}), step("take", 5)}, {[2] = {1}}, 1)`, `S.Optimize(P, "custom",
    {maxEvals = 200})`: kinds `service take`. Without `pred`, it gives `take service`: see the first bullet.
  - Empty list (service only): time 1000 × 1.35 / 7 + 60 = 252.857.
  - OQ-009: bind `pt(5900)`, hearth, service at 6000: kinds `hearth service take`, time 30 + 19.286 + 60 + 19.286 =
    128.571.
  - (b) `Geo.NearestService`, with `Geo.ServiceNpcs` stubbed, `M.useWorld` with a boat dock at 10 and one at 20000,
    `GetTime` 0, `UnitLevel` 30:
    - 12 vendors at 1100..2200 plus one at 20010: id 1, 1100 × 1.35 / 7 = 212.14. Vendor 13 is not among the 12, so it
      loses.
    - Drop one vendor: id 13, 1.93 + 180 + 1.93 = 183.857.
    - 9 vendors on continent 1, a flight master at `pt(0, 0, 1)`, a boat to `pt(900, 0, 1)`: id 108 (x 800), 180 + 100
      × 1.35 / 7 = 199.29. The 8 cap leaves out the 9th.
  - Reset `Geo.svcNear = nil` between calls.

#### objectives_spec.lua
- **FR-011 "objectives read in order"** (b, `gameData`)
  - quest 10: `objectives = {{{21}, {23, nil, 5}}, {{60}}, {{7}}, {{21, 3000}}, {{{22}, 22, "Credit"}}, {{99}}}`,
    `triggerEnd = {"Reach", {[12] = {{50,50}}}}`, `requiredSourceItems = {8}`.
  - Kinds: `kill talk object item kill explore item`, with the last one having `sourceItem == 8`.
  - `t.missing == 2` (reputation + spell).
- **FR-012 "loot / use an object / buy; at most 6" [OQ-018]** (b)
  - item `npcDrops {24}`, `objectDrops {60}`: `"item"`, monster point first (x 40), 2 points.
  - objects only: `"object"`.
  - `vendors {30, 31 (friendly false), 32 (inside a dungeon)}`: `"buy"`, 1 point.
  - `npcDrops {25}` with no spawns, plus an object: `"item"` (OQ-018).
  - Cap: `#Geo.DropSources("npc", 7 ids, q) == 6`. Zone/level order is already exact in TGD "too many sources"; cite it.
- **FR-013 "count needed" [OQ-017]** (b)
  - `RemainingTargets` with a log 3/10 gives 7; done gives nothing.
  - Pick-up: `env.C_QuestLog.GetQuestObjectives` returning `numRequired = 1` gives 1 (TQC pattern).
  - Text `"Slay 8 wolves, 3 bears and 4 boars; 1 rat; 51 bats"` with monsters `{24}, {99 (no spawns)}, {26}`:
    `defaultCount` 8 and 3, because the unlocated 99 shifts the numbers (OQ-017). Only 2..50 count.
  - No text: kill 6, object 1.
  - Source item: `bags[8] = 1` leaves it out.
  - Hidden talk: count 0 until the listed objective is done, then 1.
  - Source item left out once its `needsSource` objective is done.
- **FR-014 "sampling, dungeon entrance"** (b)
  - `ns.EntityPoints("npc", id)`: 25 spawns give 13 (step ⌊25/10⌋ = 2), 19 give 19, 20 give 10.
  - zone 500 `{{-1,-1} × 3}`: 1 point, `instance == "area500"`.
  - `OM.Instances` with one at (700, 500) (200 from the QuestieDB entrance at (500, 500)): `x == 700`, `lmin == 20`.
    Reset `Geo.instances = nil`, `Geo.dungeonInfo = {}`.
  - `triggerEnd` with 25 points: 25.
- **FR-015 "monster level, elite" [OQ-005][OQ-019]** (b)
  - `Geo.MobLevel`: (10, 13) gives 12, (10, 11) gives 11, no minLevel gives nil.
  - Targets: rank 1 gives `elite == true`, rank 0 gives false, rank 1 with no level gives `elite == nil` (OQ-019).
  - Loot from `{24 (lv 10, rank 0), 25 (lv 20, rank 1)}`: `mobLevel == 10`, `elite == false` (OQ-005).
- **FR-016 "drop rate" [OQ-005][OQ-020]** (b)
  - Questie `dropDB` rates 10 / 90 / 50 for npcs 40 (100 spawns), 41 (1), 42 (no spawns): (10 × 100 + 90 × 1) / 101 =
    10.792 (42 is left out).
  - `dropDB` answers `{}` while `Geo.drops.wowhead` has 30: `rate == nil` (OQ-020).
  - Single npc, `dropDB = false`, with fix / wowhead / pserver:
    - `5/30/60` gives 5
    - `-1/30/60` gives 30
    - `nil/30/60` gives 60
    - `nil/30/nil` gives 30
    - `-2/30/60` gives 60
- **FR-017 "escort by text"** (b, `Geo.IsEscort`, distinct ids)
  - "Escort Bob…": true.
  - `triggerEnd` "Help Bob escape the cave": true.
  - "Protect the caravan": false; with `specialFlags = 2`: true.
  - "Go with Bob": flag 2 true, flag 0 false.
- **FR-018 "objectives ordered at preparation" [OQ-016]** (b, `MakeStops`)
  - Kills at 300, 100, 200 from `pt(0)`: order 100, 200, 300.
  - Tie at ±100: the first listed (x 100).
  - `{talk needsSource at 10, item sourceItem at 500}`: item, then talk, with `afterSource == true`.
  - Points `{pt(1000), pt(150)}` after a step at 100: x 150.
  - `IsEscort` true, take, `{kill at 10, explore at 1000}`: `stops[2]` is the explore step.
- **FR-019 "raise the profession" [OQ-024]** (b)
  - `Geo.NearestSkillTrainer` returning `{p = pt(900)}`: the skill step is at x 900, before the turn-in.
  - Returning nil: `p` is a copy of the previous point (x 100, different table) and `nopin == true`.
  - `PlayerSkills` with `known = false`: `Geo.SkillNeed` returns nil. Cite TSK for the database-vs-log level (OQ-024).

#### travel_spec.lua (a; `W = S.World(P)`)
- **FR-020 "walk length"**
  - `S.WalkCost(W, pt(0), pt(700), 7, 30) == 135` (700 × 1.35 / 7, US2-1).
  - Other continent: `math.huge`.
  - Zones split at x 500, pass `{x = 500, y = 300, a = 1, b = 2}`, walk 0 → 1000: 2 × √340000 × 1.2 / 7 = 199.918,
    more than the straight 192.86.
  - 400 → 590 (190 yd): 36.643, straight.
  - Two passes at 500 and 1000: 1500 × 1.2 / 7 = 257.143, `#way == 2`.
- **FR-021 "speed" [OQ-023]** (b + a)
  - Fresh session: `ns.TravelSpeed() == 7`.
  - `IsMounted` true, `GetUnitSpeed` gives 9.8, `Geo.LearnMountSpeed()`: 9.8. Run speed 5: stays 9.8.
  - (a) with `speed = 10`: every leg in `res.travel` is d × 1.35 / 10.
- **FR-022 "danger" [KD-001][OQ-001]**
  - zones `{[1] = {min = 30}, [2] = {min = 33}}`, zone 2 at x ≥ 600, 0 → 700 at level 30: 135 × 1.5 = 202.5 (US2-2).
    At level 31 (33 ≤ 31 + 2): 135.
  - KD-001: zone 2 (min 40) from x 200, walk 0 → 300: 57.857, not checked.
  - KD-001: danger only at x < 100, walk 0 → 700: 135, the start is not sampled.
- **FR-023 "network"**
  - Nodes 1 at `pt(0)` and 2 at `pt(3000)`, both known, edge 3000: `S.Route(pt(0) → pt(3000)) == 130`; `pt(-70) →
    pt(3070)` gives 13.5 + 130 + 13.5 = 157 (US2-3).
  - Middle node unknown: 578.571, a walk.
  - Boat docks at 0 and 20000: 180; reverse 3857.143, one way.
  - (b) `UnitFactionGroup` "Horde", `OM.Transports` zeppelin 0→5000, airship 50→9000, boat with faction Horde 0→5040,
    plain boat: `Geo.Docks()` gives 3 docks (60 yd merge) and 3 links (zeppelin, airship, boat). Reset `Geo.docks,
    Geo.transports = nil`.
  - `Geo.NodeUsable`: faction 1 gives true, faction 2 false, class DRUID false, class SHAMAN true; an unknown
    faction of the character (`ns.PlayerFaction` returning nil) gives false.
- **FR-024 "hunting spots" [OQ-016]**
  - (b) npc spawns `(10,10),(12,10),(10,12),(12,12)`, `(50,50),(51,50),(50,51)`, `(90,90)`, `(-1,-1)`: `Geo.Spots`
    gives 2 spots, n 4 at (100, 100) and n 3 at (500, 500).
  - 450 spawns: `#Geo.AllSpawns == 400`.
  - `Geo.BestSpot` with `useWorld({})`, `{near = {p = pt(70), n = 3}, far = {p = pt(700), n = 20}}`, count 10:
    - near: 13.5 + 10 × 30 × 1.6 × 1.3 = 637.5
    - far: 135 + 225 = 360, so far wins
    - result: far, 2 spots, 10 kills
  - `ns.Problem.Spots` with 10 spots gives 8 entries, `work[1] = 2 × 30 × 0.75 = 45`; with `escort` set it gives nil.
  - (a) `S.Variants` of `p = pt(0)` with spots at 20 and 500: 2 variants (20 is within 30 yd).
- **FR-025 "a leg"**
  - Docks at −100, −110, −120 and at 130, plus 20130, boat from 130 to 20130: `S.Route(pt(0) → pt(20130)) == 330 ×
    1.35 / 7 + 180 = 243.643`. The 130 dock is the 4th nearest, so it is not a start hub; through it would cost
    205.07.
  - No hubs, other continent: 480.
  - `S.Route(W, nil, b) == 0`, `S.Route(W, a, nil) == 0`. Only `S.Route`: see the first bullet.
- **FR-026 "skipped transport banned once"**
  - Flight nodes as in FR-023, `ban {flight, from = pt(150)}`, route 0 → 3000 → 0 → 3000: travel 578.571, 130, 130.
    `from = pt(250)`: 130.
  - Boat with `ban {from = pt(150), to = pt(20150)}`: 3857.143; `to = pt(20250)`: 180.
  - (b) `M.follow()`, `Geo.Freeze` with a travel step `{p, task = {mode = "flight", destP}}`, `CP.Replan` captured:
    `CP.SkipStep(s)` gives `ban.mode == "flight"`, `ban.from == s.p`, `ban.to == destP`.

#### time_spec.lua (b)
- **FR-027 "fixed times"**
  - `MakeStops` take and turn-in work: 10. `Geo.FlightMasterStep(fm).work == 10` (use a `gameData` session for
    `AreaName`).
  - `GroupDungeons` `D.work == 3600`; `ServiceStep` `.work == 60`.
  - The bind (work 20) and flight-master step (work 10) are pinned in FR-044 and FR-045.
- **FR-028 "time per objective"**
  - `Geo.SpotFactor`: n 15 gives 0.75, 14 and 8 give 1, 7 and 4 give 1.25, 3 gives 1.6, `({n = 20}, 21)` gives 0.975.
  - `ns.UnitTime`: kill 30, elite 75, item rate 40 gives 75, rate nil or 0 gives 60, rate 0.5 gives 3000, object 20,
    talk/buy/explore 10.
  - US3: `Geo.BestSpot` stubbed to `spot{n = 20}` and its kills: kill ×10 gives 225; item ×5 at rate 40 gives 5 × 2.5
    × 30 × 0.75 = 281.25.
- **FR-029 "escort time" [KD-003][OQ-021]**
  - `IsEscort` true, take at `pt(0)`, explore at 1000: work 1000/2.5 − 1000/7 + 90 = 347.143, with `escort` and `glue`
    set.
  - Explore point on continent 1: 90.
  - No objective, finish at 500: the turn-in is an escort, glued, work 10 + 200 − 71.429 + 90 = 228.571.
  - Kind `"do"`: not glued.
  - `StartPlaces` with 2 places: the turn-in is not an escort, work 10.
- **FR-030 "raising a profession"**
  - `skillNeed {need = 50, have = 20}`: work 30 × 20 = 600.
  - `{need = 20, have = 20}`: max(1, 0) × 20 = 20.

#### xp_spec.lua (a)
- **FR-031 "monster XP"**
  - `S.MobXP(10, ·)`: level 10 gives 95, 14 gives 114, 7 gives ⌊95 × 4/7⌋ = 54, 4 gives 0 (gray 4), 5 gives 27, elite
    gives 190, 20 gives 114 (gap cap).
  - nil level gives 0; `(5, 2)` gives 28.
  - `(40, 31)` gives 0, `(40, 32)` gives 94.
  - `(60, 50)` gives ⌊345 × 7/17⌋ = 142, `(60, 47)` gives 0.
  - `(30, 25)` gives ⌊195 × 7/12⌋ = 113 (ZD 12); `(30, 22)` gives 0 (gray 22).
  - `S.StepXP(P, {kind = "obj", obj = {kills = 10, mobLevel = 10}}, 10) == 950`.
  - `maxLevel 60`: `S.StepXP(P, {kind = "obj", obj = {kills = 10, mobLevel = 60}}, 60) == 0`.
- **FR-032 "quest XP" [OQ-025]**
  - `S.QuestXP(20, 1000, L, 60)` for L = 25, 26, 27, 28, 29, 30, 40: 1000, 800, 600, 400, 200, 100, 100.
  - Rounding at L = 20: 1234 gives 1250, 87 gives 85, 433 gives 430, 777 gives 775. At L = 26, 1234 gives 975.
  - `TurnInXP({qLevel = 20, baseXP = 1000, xpNow = 1100}, level 20)` at L 26 gives 880; at 60 gives 0.
  - Base XP 0 and `xpNow 700`, level 20: 700 at L 20 and at L 40 (OQ-025); a quest without `qLevel`: the
    fallback, `S.TurnInXP(P, id, 30, 450) == 450`.
- **FR-033 "XP table"**
  - (b) `UnitLevel` 10, `UnitXPMax = XP_TABLE[10] × 1.5`: `Geo.XPNeeded(11) == 13200`; `XPNeeded(60) == nil` (the
    table has 59 levels).
  - (a) level 10, `xpMax 500`, `xpNeeded[10] = 100000`, `[11] = 1000`, step xp 600: `levels[2] == 11`, `xpLeft == 100`.
  - `S.LevelUp(11, 1e9, 60, {})` stays at 11.
- **FR-034 "XP at the level reached" [OQ-004][OQ-006]**
  - Level 10, `xpMax 90`, two kills of a level-10 monster: `levels[2] == 11`, `rawXP[2] == 95`, `rawXP[3] == 85` (100
    × 6/7).
  - `rested 50`, `xpMax 100`: `stepXP 145`, `rawXP 95`, `res.xp 95`, `levels[2] == 11`, `xpLeft 45`.
  - Dungeon with members `obj(2 kills)` and `turnin(xp 300)`: `rawXP == stepXP == 490`, `questXP 490`, `mobXP 0`.

#### order_spec.lua (b unless noted)
- **FR-035 "pick-up first, turn-in last" [OQ-013]**
  - `Geo.CustomConstraints` on `{take, kill, buy, kill, turnin}`: every step after the take, the turn-in after all;
    `pred[take] == nil`.
  - Two places: the objective after both, no rule between the places.
  - Take and turn-in in dungeon "H" with an objective outside: `pred[obj] == {D}`, `pred[D] == nil` (OQ-013).
- **FR-036 "free and fixed objectives" [OQ-002][OQ-003]**
  - `{kill, buy, kill}`: buy after kill 1, kill 2 after buy, kill 1 not after kill 2. The ranks follow the planned
    order (OQ-002).
  - (a) `S.FreeObjective`: item and object true; buy, escort, `fixed`, talk, explore false.
- **FR-037 "escort bound to its pick-up" [OQ-021]**
  - `ns.Problem.Custom(P {quests = {[3] = {}}}, {tasks = {T}, steps = {take, escort(glue), turnin}, …})`:
    `P.custom.steps[2].glueTo == 1`.
  - (a) `ValidCustom`: false with a step between them, true otherwise. `GroupDungeons` with the take inside a dungeon:
    `escort.glue == nil`.
- **FR-038 "prerequisites before every pick-up" [OQ-012]**
  - `M.before("Problem.lua")`: `AllPrereqs(3) = {1, 2}`, `LogById = {}`; stubs for `CustomList`, `ServiceStep`,
    `AwaitTags`, `CustomTask`.
  - `cp.pred[take3]` is `{turnin1, turnin2}` and `#tasks[3].pres == 2`.
  - A follow-up of kind `"do"` gets no rule.
- **FR-039 "cycle: rule dropped, warning"**
  - (a) `list({take 5000, take 6000, take 10}, {[1] = {2}, [2] = {1}, [3] = {1}})`: `S.Rules` gives `rules[1] = {2}`,
    `rules[2] = nil`, `rules[3] = {1}`; `steps[2].relaxed`.
  - (b) `Geo.FromSolver` stubbed: `Geo.ListRoute({custom = {steps = {{relaxed = true, src = {task = t}}}}}, opt)`
    gives `t.orderWarn`.
- **FR-040 "pick-up below its level" [KD-002][OQ-008]**
  - (a) level 30, `take {reqLevel = 32, ci = 1}`: 1 level violation, `Objective − time == 3600`.
  - Two places: 7200 (OQ-008). A dungeon member with `reqLevel 40`: 0 violations (KD-002).
  - (b) `CustomTask` with `requiredLevel 32`: `reqLevel == 32`; with 28: nil. `ListRoute` with violation `{kind =
    "level", i = 2}` gives `levelWarn`.
- **FR-041 "steps on the spot first"** (`M.follow()`, `Geo.Tracking` true, `CP.StepDone`/`Busy` false, `CP.Replan`
  captured)
  - Route `turnin(q1, 5000), take(q2, 100)`: replanned with `near.keys["take:2:nil"]`.
  - No replan when: the take is at 200; the steps are in the other order; `Busy`; a service is pending;
    `data[2].requiredLevel = 31`.
  - Objective quest level 32: replanned; 33: not.
  - Elite quest (`Geo.IsEliteQuest` true) at level 28: replanned; 29: not; `noElite` with level 20: not.
  - City: `ZoneIdAt` 1453 for x < 4000, take at 3000: replanned.
  - Every 3 s: with `env.C_Timer.NewTicker` faked to record its intervals and callbacks, `H.login` arms a
    3 s ticker whose callback runs `CP.NearbyCheck` (`Events.lua` 129).

#### recall_spec.lua
- **FR-042 "teleports" [OQ-009]** (a; speed 13.5 so time = d / 10)
  - Bind `pt(3000)`, hearth, take at 4000: `S.Simulate` gives route `[2]` hearth with `gain == 270` (400 − 30 − 100),
    `time == 130` (US2-4).
  - Glued step: no hearth, time 400.
  - Hearth plus a spell to `pt(3900)`: one per leg, the spell wins with gain 360.
  - Two long legs inside 3600 s: 1 hearth. `ready = 10000`: none.
  - `S.Objective({time = 5, violations = {{kind = "recall"}}}) == 1e12 + 1`.
  - Not ready: start `pt(0)`, bind `pt(0)`, recall `{key = "hearth", ready = 500, cd = 3600}`, route
    `start, take@1000, hearth`: `S.Evaluate` gives `wait == 400`, one `recall` violation, `time == 530`.
  - (b) `Geo.HearthReady`, `SpellKnown` (556, 3561), `SpellReady` stubbed (`SpellReady` is required: `GetTime` is a
    mock) and `Geo.areaToUi[1519] = 1519`:
    - runes 0 gives `hearth:30:3600, 556:30:900`
    - runes 2 adds 3561 with `charges 2`
    - `noRecallSpells` gives 1 source; plus `noHearth` gives 0
- **FR-043 "bind point, arrival"** (b, `gameData`, `GetBindLocation` "area12")
  - Saved bind with the same name: the saved point.
  - Otherwise, with `Geo.StartBind` nil:
    - one innkeeper (area 12): its point
    - two innkeepers: centre (20, 30), approx
    - none: zone centre (500, 500), approx
  - `StartBind` returning `pt(77)`: 77. Reset `Geo.bindGuess` each time.
  - `Geo.TeleportDest({spell = 3561, area = 12, x = 38, y = 79})`: (380, 790) approx; observed in `TeleportStore`:
    that point (`ForgetTeleportDests` between).
- **FR-044 "binding at an inn"** (a)
  - Hearth, bind nil, inn at `pt(400)`, list `{take 300, take 9000, take 450}`: `S.MoveBinds(M.search(...))` is true,
    the core is `bind@400 take@300 take@9000 take@450`, score 3384.64 → 1833.93.
  - The bind's work is 20; `res.binds` after it is the inn; the route holds a hearth.
  - `world.bind = pt(420)` (within 60 yd of the inn): false. No recall: false. Inn at −600 (more than 500 yd from
    every step): false.
- **FR-045 "flight masters" [OQ-007]**
  - (b) `OM.FlightNodes {[1] = {x 1000}}`, `Geo.fm` npc at 1100 (100 yd): id 77, npc's point. At 1150: `"node1"`, x
    1000.
  - (a) list take at 1000, fm at 1300: `AddNearbyFlightMasters` inserts 1 fm step even though the score goes 192.86 →
    260.71 (OQ-007). At 1600: 0.
  - `MoveFlightMasters`: route 30000 / 0 / 30000, fm node at 2400: kept (17357.14 → 4248.57). At 2600: false.
  - `Evaluate {start, fm(fmNode 1), take at 3000}`: `travel[3] == 130`, against 578.571 without the fm.

#### search_spec.lua (a)
- **FR-046 "route value"**
  - `S.Objective` on 3000 s / 9000 XP gives 3000, below 3120 s / 12000 XP, which gives 3120 (US6-2).
  - `SearchTry` of the same core: `score = s + 5e-7` gives false, `s + 2e-6` gives true.
- **FR-047 "search phases" [OQ-014]**
  - Fresh `T`, wrappers on `Construct`, `LocalSearch`, `DestroyAndRebuild`, `AddNearbyFlightMasters`; 3-quest list
    (`ti` 1..3), `maxEvals 5000`:
    - the sequence starts `Construct, LocalSearch, DestroyAndRebuild`
    - it ends with `AddNearbyFlightMasters`
    - 30 `Construct` calls after `DestroyAndRebuild`
  - Wrap the Move functions: the first round order is `Relocate, Spots, RemoveExtras, FlightMasters, Binds`;
    `S.OPT.MAX_SEGMENT == 6`.
  - `BuildCustom({take 1000, take 500})` gives 500 then 1000.
  - `pred {[1] = {5}}`: `#BuildCustom == 1`, the step silently left out (OQ-014).
- **FR-048 "limit and determinism" [OQ-007][OQ-015]**
  - Two fresh solvers and problems, 5-step list, `maxEvals 300`: same titles and `res.time`, 85 evaluations each.
  - `SearchOut`: evals 40000 against `MAX_EVALS` is true, 39999 false.
  - `S.clock` 31 with `maxTime 30` is true, 29 false. `S.OPT.MAX_TIME == 60` is the bench limit, since
    `tools/bench.lua` 285 sets no `maxTime`.
  - (b) `ns.Solver.Optimize` stubbed, `env.debugprofilestop` returns 5000, `Geo.Solve(P)`: goal `"custom"`,
    `opts.maxTime == 30`, `ns.Solver.clock() == 5`.

#### after_spec.lua (b)
- **FR-049 "XP and total shown" [OQ-006]**
  - `Geo.KnownNodes` returns `{}, 0`; `Geo.AddTransportStops` inserts a `travel` step.
  - `Geo.FromSolver(P, {start, {src = obj}, {src = turnin}}, res{rawXP = {0, 120, 450}, stepXP = {0, 240, 450}, at =
    {0, 100, 200}, time = 200})`:
    - `obj.xp == 120`, `turnin.xp == 450`
    - `info.total == 200`
    - the boarding step's `.at == 100`
- **FR-050 "steps done kept"**
  - `Geo.KeepDone({route = {s, A(at 100), B(300)}, info = {levels}}, A is done, {s, C(at 50), D(at 120)}, {total =
    120}, info)` gives route `s, A, C, D`.
  - `C.at == 150`, `D.at == 220`, `info.total == 220`, `A.done == true`.
  - "Time of the last step done" is the largest `at` among the done steps (`Route.lua` 482).

