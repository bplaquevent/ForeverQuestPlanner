# Implementation Plan: Roadbook computation left pending

**Branch**: `002-roadbook-pending-compute` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/002-roadbook-pending-compute/spec.md`

## Summary

A computation that fails because the position is unknown now says so in its result. `Geo.PlanCustom`
returns `nil, err, { noPosition = true }`, and the result reaches `CP.Recompute` through
`Geo.RequestPlan` / `Geo.Recompute`. On that failure, `CP.Recompute` records `State.computePending`. It
then tells the player once that the Roadbook will be computed when the position is known again, and
schedules `CP.Resume`.

`CP.Resume` already waits at login while there is no position (it tries again every `K.RESUME_RETRY`
seconds). It now also runs a pending computation, given by `CP.ComputePending()`: the list has quests and
either the last computation failed for want of a position or there is no Roadbook. That one rule covers
leaving an instance (US1) and a login with a list but no saved Roadbook (US3). The Objective button runs
`CP.DoTrackOn()` when a computation is pending (US2). `CP.DoTrackOn()` already computes a list that has
no Roadbook and then follows it. A success clears the flag, and so does "Empty".

## Technical Context

**Language/Version**: Lua 5.1 (embedded by the WoW client; Lua 5.1 Reference Manual)

**Primary Dependencies**: WoW Classic-era client API (Interface 16001); QuestieDB and OpenMap untouched

**Storage**: none new. The pending state lives in `State` (session only). The fact used at login (a list
with quests and no saved Roadbook) is already saved (`Settings().custom`, `Settings().roadbook`).

**Testing**: `tools/test.sh`, which runs `tests/test_roadbook_follow.lua` (the game faked by
`tests/harness.lua`), luacheck and `tools/check_imports.lua`. `tools/bench_compare.sh` (routes
unchanged).

**Target Platform**: Forever server client 1.60.1

**Project Type**: game addon (single project, files at the repository root, load order = `.toc`)

**Performance Goals**: while the position stays unknown, at most one timer is waiting
(`K.RESUME_RETRY` = 10 s) and each try is a constant-time check. The computation starts at most
`K.RESUME_RETRY` seconds after the position is known again.

**Constraints**: one computation at a time (`CP.RefuseWhileComputing`). No repeated chat message while
the position stays unknown. Lines of 120 characters at most. Every user-visible string goes through
`L[...]`.

**Scale/Scope**: 7 files changed (`Custom.lua`, `Roadbook.lua`, `ObjectiveButton.lua`,
`Locales/frFR.lua`, `ForeverQuestPlanner.toc`, plus `CLAUDE.md`, `README.md`), plus one test file. One new
string.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle / rule | Status | How |
|---|---|---|
| I. OWASP | Pass | No input, data exposure, tool or supply chain involved (no Cheat Sheet applies) |
| II. Platform docs | Pass | No new game API. `C_Timer.After` is already used for the login wait; the position comes from `PlayerPos()` as today |
| III. Lua 5.1 | Pass | Several return values carried through `coroutine.resume` (Lua 5.1 Reference Manual §2.11), as `Geo.RunSliced` already does |
| IV. Protocols | Pass | Semantic versioning: `fix` gives the patch bump 0.1.0 → 0.1.1; Conventional Commits `fix(roadbook): …` with `Fixes` only if an issue exists |
| V. Reusable components | Pass | The need is internal to the addon (no library schedules an addon's own computation); the existing `CP.Resume` / `CP.ScheduleResume` wait and `CP.DoTrackOn` are reused |
| VI. SOLID | Pass | SRP: `Geo.PlanCustom` tells why it failed, `CP.Recompute` records it, `CP.Resume` decides when to run again, the button only asks. OCP: another retriable cause would be one more field of the failure info |
| VII. DRY | Pass | One rule for "a computation is due" (`CP.ComputePending`), read by `CP.Resume` and the button. One wait-for-position loop (`CP.Resume`), not a second one on zone events |
| VIII. KISS | Pass | One session flag, no saved field (so no migration). One new function, three changed |
| IX. Light hexagonal | Pass | No game API added to pure files (`Solver.lua` untouched). No interface added |
| X. Known architectures | Pass | Store-and-forward / deferred retry: the request is kept and sent again when its precondition holds again, as a mail queue does when the network comes back |
| XI. Project practices | Pass | The same pattern as the login resume (`CP.ScheduleResume` with `K.RESUME_RETRY`) and the stale-timer token of `Geo.CustomChanged` (`State.customToken`) |
| Dependencies | Pass | Not touched |
| Game Data | Pass | No game data list |
| Saved Data Migrations | Pass | No change of saved structure |
| Code Rules | Pass | New function a field of `CP`; errors through `Guard` as today; no luacheck rule disabled |
| Language | Pass | English code and key, French translation in `Locales/frFR.lua` |
| Workflow | Pass | Test first in `tests/test_roadbook_follow.lua`; `## Version` 0.1.1 by `chore(release): 0.1.1`; `README.md` updated: the tracking paragraph tells the pending computation (T017) |

Post-design re-check: Pass (Complexity Tracking empty).

## Project Structure

### Documentation (this feature)

    specs/002-roadbook-pending-compute/
    ├── spec.md
    ├── plan.md              # This file
    ├── research.md          # decisions, alternatives × principles
    ├── data-model.md        # pending state and its transitions
    ├── quickstart.md        # validation scenarios
    ├── contracts/
    │   └── roadbook-computation.md   # functions changed, player-visible behaviour
    ├── checklists/requirements.md
    └── tasks.md             # Phase 2 (/speckit-tasks)

### Source Code (repository root)

    Custom.lua           # Geo.PlanCustom: failure info { noPosition = true }
    Roadbook.lua         # CP.ComputePending (new); CP.Recompute records and tells; CP.Resume runs a pending
                         # computation; CP.ScheduleResume keeps one timer; Geo.Recompute / CP.DoEmpty clear
    ObjectiveButton.lua  # CP.ObjectiveClickUnsafe: pending computation -> CP.DoTrackOn
    Locales/frFR.lua     # one new string
    ForeverQuestPlanner.toc  # ## Version: 0.1.1 (release commit)
    CLAUDE.md            # Roadbook.lua row: the pending computation
    README.md            # Tracking paragraph: the pending computation
    tests/test_roadbook_follow.lua  # case 14: pending computation (US1-US3, edge cases)

**Structure Decision**: existing layout. No new file: the behaviour belongs to the Roadbook life cycle
(`Roadbook.lua`) and the Objective button (`ObjectiveButton.lua`).

## Complexity Tracking

No deviation.
