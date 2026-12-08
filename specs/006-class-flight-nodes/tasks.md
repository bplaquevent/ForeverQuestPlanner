# Tasks: Class flight nodes and flight masters activated out of turn

**Input**: Design documents from `/specs/006-class-flight-nodes/` (spec.md, plan.md, research.md, quickstart.md)

**Tests**: required by the constitution (a change of the game logic comes with its test), written first.

**Format**: `- [ ] T### [P?] [Story?] Description with file path`

## Phase 1: Spec

- [x] T001 `specs/006-class-flight-nodes/spec.md`: replace SC-001 with the amended text (a capture of a druid near Nighthaven taken after the fix; the saved cases keep their routes, the solver being unchanged).

---

## Phase 2: User Story 1 - A class flight is known, never to activate (Priority: P1) 🎯 MVP

**Goal**: a flight node OpenMap restricts to one class counts as known to a character it is usable by, without being learned.

**Independent Test**: `tests/test_class_flight_nodes.lua` (druid: node 63 known, one-way edge 63 → 22, an activation step of node 63 done; shaman: nothing).

### Tests for User Story 1 (write first, they MUST fail before T003)

- [ ] T002 [US1] New `tests/test_class_flight_nodes.lua` (harness session; `OM.FlightNodes` faked with a regular Horde node 69, the Horde druid node 63 `class = "DRUID"`, the Thunder Bluff node 22, path 63 → 22; `OM.LearnedFlights` empty; `C_TaxiMap.GetTaxiNodesForMap` naming them; `UnitClass` DRUID, faction Horde). Checks, failing before T003:
  - druid: `Geo.KnownNodes()` holds 63, not 69; its count is 0 (learned ones only) (FR-001, panel warning);
  - the world read from the facts built on demand (`Pb.World` / `Geo.Facts`), or `Geo.liveWorld` reset first, not from the cached `Geo.World()` (its `known` flags are fixed at first build): node 63 `known = true`, edge 63 → 22 present, no 22 → 63 (FR-003, one way);
  - FR-002: with those facts, `Network.KnownStart` holds 63 and `Search.UnknownFlightMasters` does not return flight master node 63;
  - an activation step `{ kind = "fm", fmHub = { node = 63 } }`: `CP.StepDone` true (FR-004, scenario 4);
  - shaman (`UnitClass` SHAMAN): 63 neither known nor usable (scenario 3);
  - learned list naming node 69: known holds 63 and 69, count 1.

### Implementation for User Story 1

- [ ] T003 [US1] `Geo.lua` `Geo.KnownNodes`: after the learned names, add every node of `OM.FlightNodes()` with a `class` and `Geo.NodeUsable(id)` to the set, not to the count; comment citing spec 006 FR-001 and OpenMap's field; doc comment of the function and of `TaxiCount`: "count: learned at a flight map". T002 green.
- [ ] T004 [US1] Check `tests/test_openmap.lua` / `tests/openmap_expected.txt` and `tests/test_game_data.lua` (KnownNodes count) still pass (harness class SHAMAN: no change expected); adjust only if a druid case shows.

**Checkpoint**: User Story 1 works alone; `tools/test.sh` green.

---

## Phase 3: User Story 2 - A flight master activated out of turn ends its step at once (Priority: P2)

**Goal**: when a flight map opens, the activation steps not followed whose node is now known are marked done.

**Independent Test**: `tests/test_step_events.lua` (step A followed, step B later; B's node known: B done, A still followed).

### Tests for User Story 2 (write first, they MUST fail before T006)

- [ ] T005 [US2] `tests/test_step_events.lua`: a frozen route (`Geo.Frozen` faked) with step A (`fm`, followed) and step B (`fm`, later); `CP.StepDone` faked per step (B known, A not); `CP.OnGameEvent("TAXIMAP_OPENED")` with the player far from A: B marked done (`Geo.MarkDone` called with B), A not done and still followed, `CP.RefreshButton` called; with B already done: nothing marked. Also: a flight step taken with no chosen destination (`CP.taxiChosen` nil, as after a dialogue flight) moves the focus on (`CP.TakeOff` not stubbed for this check, `CP.AdvanceFocus` called). Fails before T006.

### Implementation for User Story 2

- [ ] T006 [US2] `Roadbook.lua`: `CP.FlightPathsLearned()` next to `STEP_EVENTS.fm`: for each step of `Geo.Frozen().route` with `kind == "fm"`, not `done`, not `CP.CurrentFocus()`, and `CP.StepDone(st)`: `Geo.MarkDone(st)`; if any, `CP.RefreshButton()` and `Refresh()`. In `CP.OnGameEvent`, before the focus test: `if event == "TAXIMAP_OPENED" then C_Timer.After(0, function() Guard(CP.FlightPathsLearned) end) end`. T005 green; the three existing fm checks of the file stay green.

**Checkpoint**: both stories work; `tools/test.sh` green.

---

## Phase 4: Polish

- [ ] T007 `CLAUDE.md` file table: `Geo.lua` "class flight nodes known to their class (`Geo.KnownNodes`)"; `Roadbook.lua` "flight masters activated out of turn (`CP.FlightPathsLearned`)".
- [ ] T008 `tools/test.sh` green; `tools/bench_compare.sh` unchanged routes.
- [ ] T009 In game, `specs/006-class-flight-nodes/quickstart.md` steps 1 to 5 (maintainer); SC-001 with the new capture.
- [ ] T010 Commits: `docs(spec): …` (spec, plan, tasks), `fix(roadbook): class flight nodes known to their class`, `fix(roadbook): flight master activated out of turn ends its step`, `docs: …` (CLAUDE.md); last commit `chore(release): 0.2.2` after the maintainer's in-game check; merge `--no-ff`, tag `v0.2.2`. Merge this branch into `main` before spec 005; spec 005 then merges `main` (the `.toc` version is resolved there: 0.3.0).

---

## Dependencies & Execution Order

- T001 first (done). User Story 1 (T002 → T003 → T004) and User Story 2 (T005 → T006) touch different files (`Geo.lua`, `Roadbook.lua`) and are independent; T002 and T005 may be written in parallel.
- Polish (T007 to T010) after both stories; T009 needs the maintainer; T010 last.
- MVP: User Story 1 (the reported defect).
