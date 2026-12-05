# Implementation Plan: Solver rewrite

**Branch**: `004-solver-rewrite` | **Date**: 2026-12-05 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/004-solver-rewrite/spec.md`

## Summary

A new Roadbook solver in pure Lua, in modules under `Solver/` gathered into `ns.RouteSolver`, receives
the facts of the list (data-model.md) and gives the route, the quests left out with their reason, and
each step's times, XP and level. It is built and checked beside `Solver.lua`, module by module, tests
first; the bench compares both on new captures made in game. Then the switch: the game builds facts
instead of times, XP and spots, every caller asks the new solver, `Solver.lua` and the game-side
computations are deleted, and the version becomes 0.2.0.

## Technical Context

**Language/Version**: Lua 5.1 (the game's)

**Primary Dependencies**: QuestieDB (quest data, `QuestXP.db` levels and base XP), OpenMap (flight
network) through `OpenMapLink.lua`; busted, luacov, luacheck in the test image

**Storage**: saved variables: `ForeverQuestPlannerSettings` (lists, Roadbooks: migration step when their
structure changes), `ForeverQuestPlannerBench` (captures, `capture` migration set)

**Testing**: busted specs `tests/solver/<module>_spec.lua` (one `describe("Module.Function")` per
function, `tools/check_solver.lua`) and one `describe("FR-0xx …")` per requirement of spec 004; spec
003's checks `tests/computation/` repointed at the switch; `tools/test.sh`

**Target Platform**: Forever client 1.60.1 (Interface 16001); the bench `tools/bench.lua` on Lua 5.1

**Project Type**: World of Warcraft addon

**Performance Goals**: a list of 20 quests within 30 s in game, the game playable (15 ms slices);
the number of routes evaluated in 30 s measured and recorded (SC-006)

**Constraints**: no game API in `Solver/`; clock, pause and randomness passed in a context; 200 locals
and 60 upvalues per function; lines ≤ 120; no luacheck directive; nothing reaches the player before
the switch

**Scale/Scope**: about 10 solver modules (~2000 lines), the game side of `Planner.lua`, `Problem.lua`,
`Custom.lua`, `Route.lua`, `Services.lua`, `QuestData.lua`, `Geo.lua` rewired; `Solver.lua` and
`tests/test_solver.lua` deleted

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle or rule | Status |
|---|---|
| I. OWASP | N/A: no input handling, exposure or new tool |
| II. Platform documentation | `debugprofilestop`, `coroutine` (game's Lua) as today; QuestieDB `Support.Get("QuestXP").db` documented by `src/support/data.lua`; Questie's Forever XP branch read as the source of the fractions (R1) |
| III. Lua 5.1 | no later feature; module functions are table fields, so no 200-locals or 60-upvalues risk |
| IV. Protocols | semver: the switch is a `feat`, 0.1.1 → 0.2.0; Conventional Commits `feat(solver)`, `test(solver)`, `refactor(roadbook)`; Markdown |
| V. Reusable components | Questie's `GetQuestLogRewardXP` studied, not callable (R1); the current algorithms reused after their rules are checked (R2) |
| VI. SOLID | one module per responsibility (R2); the API module is the only entry for the game (D1) |
| VII. DRY | one solver after the switch; facts only (FR-002); kept rules stay in spec 003; one coverage helper for specs 003 and 004 (R10) |
| VIII. KISS | the current search kept, its moves reused; no new algorithm without a failing rule (R2, R4) |
| IX. Light hexagonal | `Solver/` pure; clock, pause and randomness injected (R3); facts built by the game (`Problem.lua`) |
| X. Known architectures | strangler fig (approved 2026-11-28); constraint-based local search as today |
| XI. Project practices | pure module loaded by the game and the bench like `Migrations.lua`; `.toc` the only file list; harness hooks for tests |
| Saved data migrations | `levelWarn` dropped from saved Roadbooks by a numbered step with its test (R8); captures: new `capture` version, old ones kept (R9) |
| Code rules | `local _, ns = ...`, imports and `-- Shared with the next files.` in every module (R2); strings through `L[...]` with frFR (R7) |
| Tests / Checks / Git | tests first per module; `tools/test.sh` before each commit; branch `004-solver-rewrite`; merge after the maintainer's in-game check |

Result: PASS, one deviation tracked below.

## Project Structure

### Documentation (this feature)

```text
specs/004-solver-rewrite/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── route-solver.md   # the API the game calls
│   └── capture.md        # /fqp dump facts, read by the bench
└── tasks.md              # /speckit-tasks
```

### Source Code (repository root)

```text
Solver/                    # new, listed in ForeverQuestPlanner.toc right after Solver.lua
├── RouteSolver.lua        # namespace ns.RouteSolver, Context (clock, pause, random)
├── XP.lua                 # theme 2: monster, quest, turn-in XP, levels, rested
├── World.lua              # theme 3: zones grid, passes graph
├── Walk.lua               # theme 3: walk way, length, danger per piece
├── Network.lua            # theme 3: flights, lines, shortest ways, legs, bans
├── Spots.lua              # theme 4: hunting spots from spawns, density factor
├── Objectives.lua         # theme 4: time on the spot of every step, loot weighting, escort
├── Order.lua              # theme 5: mandatory rules, left-out quests, dungeon visits
├── Recall.lua             # theme 6: teleports, binds
├── Simulate.lua           # route evaluation: times, waits, XP, levels, feasibility
├── Search.lua             # theme 8: construction, moves, destroy and rebuild, flight masters
└── Plan.lua               # API: Plan, Travel, Legs, QuestXP, LevelReach (contracts/route-solver.md)
Problem.lua                # game side: facts of the list (Geo.Facts), /fqp dump
Planner.lua, Custom.lua, Route.lua, Services.lua, QuestData.lua, Geo.lua   # rewired at the switch
Solver.lua, tests/test_solver.lua                                          # deleted at the switch
tests/solver/              # <module>_spec.lua, requirements_spec.lua, quality_spec.lua
tests/coverage.lua         # requirement coverage helper, used by specs 003 and 004
tools/bench.lua            # loads Solver/ from the .toc; --compare old vs new on a facts capture
```

**Structure Decision**: modules of the approved layout (2026-11-28), one file per theme part; the
game-side files keep their roles of the `CLAUDE.md` file table, without computations.

## Delivery phases

Each phase ends with `tools/test.sh` green and one commit; the player sees nothing before phase 9.

1. **Setup**: `Solver/RouteSolver.lua`, `.toc` entries, bench and harness load `Solver/` from the
   `.toc`, `tests/coverage.lua`.
2. **Facts and capture (US1)**: `Geo.Facts` in `Problem.lua` beside `Geo.Problem`; `/fqp dump` saves
   both; a test build for the maintainer to capture cases in game (quickstart).
3. **XP (US5)**, 4. **travel (US3)**, 5. **time on the spot (US4)**, 6. **mandatory rules (US2)**,
   7. **teleports and flight masters (US6)**, 8. **simulation and search (US1, US8)**: each module
   tests first; after the simulation, the routes per second measured on the bench, then in game
   (SC-006) before tuning the search.
9. **Switch (US7, US9)**: game rewired, old code deleted, migration, locales, spec 003 checks
   repointed, README, `chore(release): 0.2.0` after the maintainer's in-game check.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| VII. DRY: two solvers in the tree until the switch (phases 1–8) | each rule checked alone and compared with the old route before the player gets it | rewriting `Solver.lua` in place mixes regressions with decided changes (approved 2026-11-28) |
