# Tasks: Flight point names in the Roadbook steps

**Input**: Design documents from `/specs/007-flight-point-names/` (spec.md, plan.md, research.md, quickstart.md)

**Tests**: required by the constitution (a change of the game logic comes with its test), written first.

**Format**: `- [ ] T### [P?] [Story?] Description with file path`

## Phase 1: User Story 1 - An activation step names its flight point (Priority: P1) 🎯 MVP

**Goal**: the step that activates a flight master is titled by its flight point's name (FR-001, FR-002).

**Independent Test**: `tests/test_flight_point_names.lua` (two flight masters of Les Tarides: two titles naming
La Croisée and Camp Taurajo; the fallbacks).

### Tests for User Story 1 (write first, they MUST fail before T002)

- [X] T001 [US1] New `tests/test_flight_point_names.lua`, harness session as `tests/test_class_flight_nodes.lua`:
  `OM.FlightNodes` replaced at `OpenMapLink.lua`'s load with node 25 `"The Crossroads, The Barrens"` and node 77
  `"Camp Taurajo, The Barrens"` (Horde, `c = 1`), node 23 `"Orgrimmar, Durotar"` (Horde, `c = 1`, for T004),
  `OM.FlightPaths` with 25 → 77, `OM.LearnedFlights` empty; `env.C_TaxiMap.GetTaxiNodesForMap` returning
  `{ nodeID = 25, name = "La Croisée, Les Tarides" }`, `{ nodeID = 77, name = "Camp Taurajo, Les Tarides" }`,
  `{ nodeID = 23, name = "Orgrimmar, Durotar" }`; `env.C_Map.GetAreaInfo` returning `"Les Tarides"` for area 17 and
  `"Durotar"` for area 14;
  faction Horde; `Geo.Docks` and `Geo.Passes` stubbed as in that file. Flight masters
  `{ id = 3615, node = 25, name = "Devrak", p = { c = 1, x = …, y = …, area = 17 } }` and
  `{ id = 10378, node = 77, name = "Omusa Thunderhorn", p = { …, area = 17 } }`. Checks, with
  `local prefix = ns.L["Activate the flight path of "]`:
  - scenario 1: `Geo.FlightMasterStep(devrak).task.title == prefix .. "La Croisée, Les Tarides"`, Omusa's
    `== prefix .. "Camp Taurajo, Les Tarides"`, the two differ; each `fmHub.name` equals its flight point's
    name (fails on the current code: both "Les Tarides");
  - scenario 2: a flight master alone in its zone (node 23, `area = 14`): titled
    `prefix .. "Orgrimmar, Durotar"`;
  - scenario 3: `CP.StepSummary(step)` returns that title as its title (after the icon) and
    `CP.StepLine(step)` contains it;
  - FR-002 level 2: `Geo.taxiNames = nil` and the game's list without node 25: title
    `prefix .. "The Crossroads, The Barrens"` (OpenMap's name); the list restored and `Geo.taxiNames = nil`
    afterwards;
  - FR-002 level 3: a flight master on node 999 (unknown to the game and to OpenMap), area 17, name "Devrak":
    title `prefix .. "Les Tarides (Devrak)"`, `fmHub.name == "Les Tarides (Devrak)"`.

### Implementation for User Story 1

- [X] T002 [US1] `Custom.lua` `Geo.FlightMasterStep(fm)`: `local name = fm.node and Geo.NodeName(fm.node)`; when
  `not name or name == "?"`, `name = (AreaName(fm.p.area) or "?") .. " (" .. (fm.name or "?") .. ")"`; use
  `name` for `fmHub.name` and in `task.title = L["Activate the flight path of "] .. name`; comment above the
  function: "named by its flight point (the name the flight steps use), else its zone and flight master
  (spec 007 FR-001, FR-002)". No new `L[...]` key. T001 green.

**Checkpoint**: User Story 1 works alone; `tools/test.sh` green.

---

## Phase 2: User Story 2 - Flight and transport steps keep the names of the flight points (Priority: P2)

**Goal**: tests fix the naming of flight and dock steps, and the same name for one flight point across kinds
(FR-003, FR-004, FR-005). No code change expected.

**Independent Test**: the US2 checks of `tests/test_flight_point_names.lua`.

- [X] T003 [US2] `tests/test_flight_point_names.lua`, flight steps: with `Geo.liveWorld = nil`, `Geo.World()`
  names nodes 25 and 77 `"La Croisée, Les Tarides"` and `"Camp Taurajo, Les Tarides"` (`W.nodes[id].name`);
  `Geo.TravelStep({ mode = "flight", from = p25, to = p77, fromName = W.nodes[25].name,
  toName = W.nodes[77].name }, 0).task.title == ns.L["Take the flight"] .. ns.L[": "] ..
  "La Croisée, Les Tarides -> Camp Taurajo, Les Tarides"` (scenario 1); the activation step of node 25
  (`fmHub.name`) equals `W.nodes[25].name` (FR-005).
- [X] T004 [US2] `tests/test_flight_point_names.lua`, docks: `env.CreateVector2D` faked, and
  `GetMapPosFromWorldPos` / `GetMapInfo` added to the existing `env.C_Map` (T001's `GetAreaInfo` kept; map named
  `"Durotar"`); `Geo.DockName` at a point within `K.DOCK_TOWN` of node 23 → `"Orgrimmar"` (scenario 2); at a
  point far from every node → `"Durotar"`; with `GetMapPosFromWorldPos` returning nothing → the line's name
  passed as `route` (scenario 3).
- [X] T005 [US2] Run the file: T003 and T004 pass on the code as it is (characterization); if one fails, stop
  and report: a change of `Geo.NodeName` or `Geo.DockName` is outside this plan.

**Checkpoint**: both stories covered; `tools/test.sh` green.

---

## Phase 3: Polish

- [X] T006 `tools/test.sh` green (luacheck, imports, tests); `tools/bench_compare.sh`: 0 differences (SC-001).
  `tests/test_roadbook_solve.lua` gave no OpenMap flight data for its flight master's node: its fixture now names
  node 3 (OpenMap and the game's list) and checks the step's title.
- [ ] T007 In game, `specs/007-flight-point-names/quickstart.md` steps 1 to 4 (maintainer, SC-003).
- [ ] T008 Commits on the maintainer's request: `docs(spec): specify, plan and split flight point names`
  (spec, checklist, plan, research, quickstart, tasks), `fix(roadbook): name activation steps by their flight
  point` (Custom.lua, test); after the in-game check, `chore(release): 0.3.1` (`ForeverQuestPlanner.toc`); merge
  `--no-ff` into `main`, annotated tag `v0.3.1`, push on request.

---

## Dependencies & Execution Order

- T001 → T002 (User Story 1). T003 and T004 (User Story 2) are in the same file as T001, so written after it;
  they do not depend on T002. T005 after T003-T004.
- Polish after both stories; T007 needs the maintainer; T008 last.
- MVP: User Story 1 (the reported defect).
- Parallel: none worth it (one test file, one code file).
