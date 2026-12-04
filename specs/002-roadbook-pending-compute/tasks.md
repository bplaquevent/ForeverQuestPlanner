---
description: "Tasks of feature 002: Roadbook computation left pending"
---

# Tasks: Roadbook computation left pending

**Input**: Design documents from `specs/002-roadbook-pending-compute/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/roadbook-computation.md,
quickstart.md

**Tests**: required (constitution "Tests": a change of the game logic comes with its test). Each test task
comes before the code it checks and fails until that code exists. Tests run with `tools/test.sh`.

**Organization**: by user story; Setup and Foundational first.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1–US3 of spec.md

## Path Conventions

- Paths are relative to the repository root (single project, load order = `ForeverQuestPlanner.toc`).
- Code rules of the constitution: 120 characters per line, no luacheck directive, user strings through
  `L[...]` with their French in `Locales/frFR.lua` (keys roughly alphabetical), new functions as fields
  of `CP` / `Geo`.
- Every new test goes in a new block `-- 14. a computation left pending (specs/002-roadbook-pending-compute)`
  of `tests/test_roadbook_follow.lua`, placed before case 13. Each sub-case is a `do … end` block with
  its own `session()`. Its stubs are those of case 12 (`CP.CurrentFocus`, `CP.ClearFocus`,
  `CP.FocusNext`, `CP.StopFocus`, `CP.StepDone`, `CP.Busy`, `CP.RefuseWhileComputing`,
  `Geo.ServicePending`, `t.env.GetTime`, a `Geo.RequestPlan` stub counting its calls). Call them **S12**,
  with these additions:
  - `CP.FocusNext = function() local fz = Geo.Frozen() focus = fz and fz.route[2] or nil end`, because
    `CP.DoTrackOn` calls it when there may be no Roadbook;
  - the `Geo.RequestPlan` stub returns, by a local `mode`: `"ok"` →
    `cb({ start, plan[1], plan[2] }, nil, { count = 1, xp = 0, total = 0, levels = { 30, 30, 30 },
    custom = true })`; `"nopos"` →
    `cb(nil, "Position inconnue (en instance ou carte indisponible).", { noPosition = true })`;
    `"other"` → `cb(nil, "no")`;
  - `msgs(t, text)`: counts the lines of `t.log.chat` containing `text` (plain `find`).
- The new French message, called **WAIT** below, is « Le Roadbook sera calculé dès que votre position
  sera de nouveau connue. » (`data-model.md`, Pending computation; contract "Player-visible behaviour").

---

## Phase 1: Setup

**Purpose**: let the tests take the position away

- [X] T001 In `tests/test_roadbook_follow.lua`, `session()`: add a local `posKnown = true`. Make the hook
  `before("Roadbook.lua", …)` set `ns.PlayerPos = function() if posKnown then return pos end end`. Add
  `setPosKnown = function(v) posKnown = v end` to the returned table. Likewise add a local
  `geoReady = true`, the hook `ns.GeoReady = function() return geoReady end`, and
  `setGeoReady = function(v) geoReady = v end`. Cases 1–13 are unchanged and still pass.

---

## Phase 2: Foundational (the pending state)

**Purpose**: the failure cause, the flag, `CP.ComputePending` and the message (data-model.md, Pending
computation: `State.computePending`, failure info `noPosition`), used by every story

- [X] T002 Write the tests of sub-case 14a in `tests/test_roadbook_follow.lua`. All fail before T003–T008.
  - **No position:** a separate session
    `H.session(nil, { ["Route.lua"] = function(n) n.PlayerPos = function() return nil end end })`,
    then `local r, err, info = ns.Geo.PlanCustom()`. Check
    `r == nil and info and info.noPosition == true and err == ns.L["Unknown position (in an instance or map unavailable)."]`.
  - **Failure for want of a position:** a `session()` with S12, list `{ { id = 1 } }`, `mode = "nopos"`,
    then `CP.Recompute(true)`. Check `t.State.computePending == true`, `msgs(t, "Position inconnue") == 1`,
    `msgs(t, WAIT) == 1`, and that a timer is waiting (`t.tick()` runs `CP.Resume`; checked in US1).
  - **`CP.ComputePending()`:** true with the flag set. False with an empty list (`Settings().custom = nil`),
    flag set or not. True with a list, no flag and no Roadbook. False with a list, a frozen Roadbook
    (`freeze(t.Geo, step("take", 1, 10))`) and no flag.
  - **Failure for another cause:** `mode = "other"`, then `CP.Recompute(true)`.
    `t.State.computePending == nil` and `msgs(t, WAIT)` unchanged.
  - **Success:** `mode = "ok"`, then `CP.Recompute(true)`. `t.State.computePending == nil` and the Roadbook
    is followed (`focus ~= nil`).
  - **"Empty":** set the flag, stub `Geo.CustomSetList = function() end` and
    `Geo.MapOwner = function() return nil end`, then `CP.DoEmpty()`. `t.State.computePending == nil`.
  - **List emptied:** set the flag, `Settings().custom = { list = {} }`, then `Geo.CustomChanged()`.
    `t.State.computePending == nil`.
- [X] T003 [P] In `Custom.lua`, `Geo.PlanCustom`: change the line
  `if not pos then return nil, L["Unknown position (in an instance or map unavailable)."] end` so the
  return gets a third value `{ noPosition = true }`. The line becomes two lines (`if not pos then` /
  `return …` / `end`) if it would exceed 120 characters. Update the comment above the function: "On
  failure: nil, error, and { noPosition = true } when the position is unknown."
  (contract `Geo.PlanCustom`; data-model.md failure info `noPosition`)
- [X] T004 [P] In `Custom.lua`, `Geo.CustomChanged`, empty-list branch: add `State.computePending = nil`
  after `State.customUnplanned = nil` (data-model.md `State.computePending`, row "list emptied")
- [X] T005 In `Roadbook.lua`, just before `function CP.Recompute`: add
  ```lua
  -- A computation is due (specs/002-roadbook-pending-compute): the list has quests, and its last computation
  -- failed for want of a position, or there is no Roadbook yet.
  function CP.ComputePending()
    return #Geo.CustomList() > 0 and (State.computePending == true or not Geo.HasRoadbook())
  end
  ```
  (data-model.md, Pending computation)
- [X] T006 In `Roadbook.lua`, `CP.Recompute`: the callback becomes `function(route, err, info)`. In its
  failure branch, right after `Print(err or L["The Roadbook is empty: no step to follow."])`, add
  ```lua
  State.computePending = info and info.noPosition or nil -- computed again when the position is back
  if State.computePending then
    Print(L["The Roadbook will be computed when your position is known again."])
    CP.ScheduleResume(K.RESUME_RETRY)
  end
  ```
  Add to the function's comment: "A failure for want of a position leaves the computation pending
  (CP.ComputePending), run by CP.Resume." (contract `CP.Recompute`; data-model.md
  `State.computePending`)
- [X] T007 In `Roadbook.lua`, `Geo.Recompute`: after `Geo.AdoptPlan(route, info)` add
  `State.computePending = nil`. In `CP.DoEmpty`, after `State.customUnplanned = nil` add
  `State.computePending = nil`. (data-model.md `State.computePending`, rows "success" and "Empty")
- [X] T008 [P] In `Locales/frFR.lua`: add, after the key
  `"The Roadbook is empty: no step to follow."`,
  `L["The Roadbook will be computed when your position is known again."] =` followed by WAIT on the next
  line (indented two spaces), as the long entries of the file are written.

**Checkpoint**: sub-case 14a passes; cases 1–13 still pass.

---

## Phase 3: User Story 1 - Computation resumed when the position is known again (Priority: P1) 🎯 MVP

**Goal**: the pending computation runs once the position is back (FR-002, FR-003, FR-006, FR-007).

**Independent Test**: sub-case 14b.

### Tests for User Story 1

- [X] T009 [US1] Write sub-case 14b in `tests/test_roadbook_follow.lua`, using a `session()` with S12 and the
  list `{ { id = 1 } }`. Every check fails before T010–T011.
  - **Scenarios 1–2:** `t.setPosKnown(false)`, `mode = "nopos"`, `CP.Recompute(true)`, then switch the
    stub to `mode = "ok"`. After `t.tick()`: not computed (`computed == 1`), and `msgs(t, WAIT) == 1` and
    `msgs(t, "Position inconnue") == 1`, still once each. After a second `t.tick()`: the same (silent
    wait, SC-003). Then `t.setPosKnown(true)` and `t.tick()`: `computed == 2`, `focus ~= nil`,
    `t.State.computePending == nil`.
  - **Scenario 4 (paused):** a new session. `Geo.SetPaused(true)`, the same failure, then the position
    back and `t.tick()`. Computed (`computed == 2`), `focus == nil`, `Geo.Paused()`.
  - **Scenario 3 (former Roadbook followed):** a new session. `freeze(Geo, step("take", 1, 10))`,
    `focus = Geo.Frozen().route[2]`, then the failure with no position. `focus` is unchanged (FR-007).
    Then the position back and `t.tick()`: `computed == 2`.
  - **One timer:** a new session with no position. Three `CP.Recompute(true)` in a row with
    `mode = "nopos"` (`computed == 3`, three error messages: one per request). Then the position back,
    `mode = "ok"`, and one `t.tick()`: `computed == 4`, not 6.
  - **Busy:** a new session. `CP.Busy = function() return true end` and the position known; a failure
    scheduled by `mode = "nopos"` once, then `mode = "ok"`. `t.tick()`: not computed. Then
    `CP.Busy` false and `t.tick()`: computed.

### Implementation for User Story 1

- [X] T010 [US1] In `Roadbook.lua`, `CP.Resume`: replace its body with
  ```lua
  -- A computation under way ends with the focus.
  if State.computing then return end
  local pending = CP.ComputePending()
  if not pending and (Geo.Paused() or Geo.Tracking() or not Geo.FrozenRec()) then return end
  if CP.Busy() or not PlayerPos() or not GeoReady() then
    CP.ScheduleResume(K.RESUME_RETRY)
    return
  end
  if pending then
    CP.Recompute(true) -- followed unless paused; the steps done stay
    return
  end
  if Geo.IsFinished() then return end
  if not CP.Replan(L["Roadbook resumed: the steps to come are computed again. "]) then CP.FocusNext(false) end
  ```
  Add to its comment above: "A computation left pending (CP.ComputePending) is run as soon as the
  position is known, paused or not." and make it say it also waits "while the map is not ready". (contract `CP.Resume`)
- [X] T011 [US1] In `Roadbook.lua`, `CP.ScheduleResume`: only the last timer runs (research.md R5;
  data-model.md `CP.resumeToken`)
  ```lua
  function CP.ScheduleResume(delay)
    CP.resumeToken = (CP.resumeToken or 0) + 1
    local token = CP.resumeToken
    C_Timer.After(delay or K.RESUME_DELAY, function()
      if token == CP.resumeToken then Guard(CP.Resume) end
    end)
  end
  ```

**Checkpoint**: 14a and 14b pass; case 12 (login resume) still passes.

---

## Phase 4: User Story 2 - The Objective button starts a pending computation (Priority: P1)

**Goal**: a click starts a pending computation and turns the tracking on (FR-004).

**Independent Test**: sub-case 14c.

### Tests for User Story 2

- [X] T012 [US2] Write sub-case 14c in `tests/test_roadbook_follow.lua`, using a `session()` with S12,
  `CP.ShowActive` stubbed to count `shown`, and `mode = "ok"`.
  - **Scenario 1:** list `{ { id = 1 } }`, no Roadbook. `CP.ObjectiveClickUnsafe("LeftButton")` gives
    `computed == 1`, `focus ~= nil`, `shown == 0`.
  - **Scenario 1, paused:** a new session. `Geo.SetPaused(true)`, then the click. Computed and followed,
    `not Geo.Paused()`.
  - **Scenario 2:** a new session. Position unknown, `mode = "nopos"`, two clicks. `computed == 2` and
    `msgs(t, WAIT) == 2` (told again on each request).
  - **Scenario 3:** a new session. Empty list (`Settings().custom = nil`), then the click. `shown == 1`
    and `computed == 0`.
  - **Scenario 4:** a new session. List, no Roadbook, `t.State.computing = true`, then the click.
    `computed == 0`.

### Implementation for User Story 2

- [X] T013 [US2] In `ObjectiveButton.lua`, `CP.ObjectiveClickUnsafe`: right after the line
  `if State.computing and not (Geo.Tracking() and CP.CurrentFocus()) then return end`, add
  ```lua
  -- A computation left pending (list never computed, or failed for want of a position): computed now, tracked.
  if not State.computing and CP.ComputePending() then
    CP.DoTrackOn()
    return
  end
  ```
  Update the function's comment: "List with a computation pending: it is computed and tracked." (contract
  `CP.ObjectiveClickUnsafe`)

**Checkpoint**: 14c passes; `tests/test_ui.lua` still passes.

---

## Phase 5: User Story 3 - Computation pending at login (Priority: P2)

**Goal**: at login, a list with quests and no saved Roadbook is computed (FR-005). The code is T010; this
phase checks it.

**Independent Test**: sub-case 14d.

### Tests for User Story 3

- [X] T014 [US3] Write sub-case 14d in `tests/test_roadbook_follow.lua`, using a `session()` with S12
  and `mode = "ok"`.
  - **Scenario 1:** list `{ { id = 1 } }`, no saved Roadbook, then `CP.Resume()`. `computed == 1` and
    `focus ~= nil`.
  - **Scenario 2:** a new session, position unknown, then `CP.Resume()`. `computed == 0` and no line
    added to `t.log.chat`. Then `t.setPosKnown(true)` and `t.tick()`: `computed == 1`.
  - **Failure for another cause:** a new session, `mode = "other"`, then `CP.Resume()`. `computed == 1`.
    `t.tick()` runs no timer (`computed == 1`): no automatic retry.
  - **Map not ready:** a new session, `t.setGeoReady(false)`, then `CP.Resume()`: `computed == 0`. Then
    `t.setGeoReady(true)` and `t.tick()`: `computed == 1`.

### Implementation for User Story 3

- [X] T015 [US3] No code beyond T010. Check that 14d passes; if it does not, stop and go back to plan
  mode.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T016 [P] In `CLAUDE.md`, the `Roadbook.lua` row of the files table: after `CP.Replan (…)`, add
  `, a computation left pending run again (`CP.ComputePending`, `CP.Resume`)`. Keep the row a single line.
- [X] T017 [P] In `README.md`, the **Tracking** paragraph (line ~31): after "…or while your position is
  unknown)." add the sentence "A list whose Roadbook could not be computed because your position was
  unknown (in an instance) is computed as soon as it is known again, and a list with no Roadbook is
  computed at login; a click on the Objective button computes it at once and turns the tracking on."
- [X] T018 Run `tools/test.sh` (Docker running): every check and test green, including luacheck,
  `tools/check_imports.lua`, and 120-character lines.
- [X] T019 Run `tools/bench_compare.sh`: 0 differences.
- [ ] T020 Commits, on the branch:
  (a) once `tools/test.sh` passes and with the maintainer's agreement, commit the fix and the spec
  artifacts as `fix(roadbook): compute again a Roadbook left pending`;
  (b) after the maintainer's in-game check (quickstart.md "In game"), set `## Version: 0.1.1` in
  `ForeverQuestPlanner.toc` and commit it as `chore(release): 0.1.1`, the last commit on the branch.
- [ ] T021 After the release commit, only at the maintainer's request: merge into `main` with
  `git merge --no-ff 002-roadbook-pending-compute`, tag the merge commit `git tag -a v0.1.1 -m "0.1.1"`,
  and push `main` and the tag.

---

## Dependencies & Execution Order

### Phase Dependencies

- Setup (T001) → Foundational (T002–T008) → US1 (T009–T011) → US2 (T012–T013) and US3 (T014–T015) →
  Polish (T016–T021).

### User Story Dependencies

- US1 needs Foundational. US2 needs Foundational only: the button calls `CP.DoTrackOn`, which exists
  already. US3 needs T010 (US1).

### Within Each User Story

- The tests first and failing, then the code, then the checkpoint.

### Parallel Opportunities

- T003, T004 (`Custom.lua`) and T008 (`Locales/frFR.lua`) can run in parallel with T005–T007
  (`Roadbook.lua`).
- T009, T012 and T014 write in the same test file: in order.
- T016 and T017 can run in parallel with T018.

## Parallel Example: Foundational

    T003 + T004 Custom.lua  |  T005–T007 Roadbook.lua  |  T008 Locales/frFR.lua

## Implementation Strategy

### MVP First (User Story 1 Only)

Setup + Foundational + US1 fixes the reported bug: the computation runs again by itself after leaving the
dungeon.

### Incremental Delivery

Then US2 (button), US3 (login check), Polish; one `fix` commit, then the `chore(release): 0.1.1` commit.

## Notes

- A task needing a decision not written here stops and goes back to plan mode.
- Commit only with the maintainer's agreement.
