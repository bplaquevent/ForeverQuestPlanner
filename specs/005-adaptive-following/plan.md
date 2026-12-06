# Implementation Plan: Adaptive following of the Roadbook

**Branch**: `005-adaptive-following` | **Date**: 2026-12-06 | **Spec**: [spec.md](spec.md)

## Summary

While the Roadbook is followed, a check compares, from the player's position, the time left of the saved
order with the best order found by a short search from that order (`Plan.Improve`). A gain of 30 s or more
computes the Roadbook again (`CP.Replan`), with the saved order as incumbent so that the result is never
worse. The check replaces `CP.NearbyCheck` and everything of "steps on the spot first".

## Technical Context

**Language/Version**: Lua 5.1 (the game's)
**Primary Dependencies**: the solver (`Solver/`), QuestieDB, OpenMap as today; no new one
**Storage**: none: the search state is not saved (FR-010)
**Testing**: busted specs `tests/solver/improve_spec.lua`, `describe("FR-0xx …")` per requirement of spec 005
(`tests/coverage.lua`); game side `tests/test_adaptive_check.lua`; `tools/test.sh`
**Target Platform**: Forever client 1.60.1; bench on Lua 5.1
**Performance Goals**: a check under 20 ms per frame and 1 s in all on a 20-quest list (SC-002), measured on the
bench and in game (trace)
**Constraints**: no game API in `Solver/`; slices of `K.SLICE_MS`; lines ≤ 120; no luacheck directive
**Scale/Scope**: solver +2 functions and one fact field; game side `Roadbook.lua`, `Problem.lua`, `Custom.lua`
(near-first code removed), locales, README, CLAUDE.md

## Constitution Check

| Principle or rule | Status |
|---|---|
| I. OWASP | N/A: no input, exposure or tool |
| II. Platform documentation | `debugprofilestop`, `coroutine`, events as in `Events.lua` |
| III. Lua 5.1 | no later feature |
| IV. Protocols | minor version 0.3.0 (`feat`); Conventional Commits |
| V. Reusable components | none: the solver is ours (R1) |
| VI. SOLID | `Plan.Improve` and `Plan.Reposition` in the API module; the check in `Roadbook.lua` (one reason to change each) |
| VII. DRY | one rule replaces two; the check reuses `Simulate.Run`, `Search.Local`, `CP.Replan`; the rules of what may come first stay the solver's (FR-006) |
| VIII. KISS | one threshold, no setting, one cache (R2, R3) |
| IX. Light hexagonal | `Solver/` pure; the game builds keys and positions only |
| X. Known architectures | GPS off-route detection with a threshold; replanning from the current state |
| XI. Project practices | pure functions in `Plan.lua`; events through `CP.OnGameEvent`; trace through `Geo.Trace` |
| Saved data migrations | none: nothing saved changes (FR-010) |
| Code rules | imports/exports per file; messages through `L[...]` with frFR (FR-009) |
| Tests / Checks / Git | tests first; `tools/test.sh` before each commit; branch `005-adaptive-following` |

Result: PASS, no deviation.

## Project Structure

specs/005-adaptive-following/: plan.md, research.md, data-model.md, quickstart.md,
contracts/adaptive-check.md, tasks.md (/speckit-tasks).

Source: `Solver/Plan.lua` (`Plan.Reposition`, `Plan.Improve`, `facts.incumbent` in `Plan.Run`),
`Solver/Search.lua` (`Search.Run` tries the incumbent first), `Roadbook.lua` (`CP.AdaptCheck`, constants
`K.ADAPT_GAIN` = 30 and `K.ADAPT_TICK` = 3, `Geo.Recompute` keeps the saved plan on `info.kept`),
`Problem.lua` (`Geo.Facts` fills `facts.incumbent` when `opts.adapt`), `Events.lua` (ticker, arrival events),
`Custom.lua`/`Roadbook.lua`/`Planner.lua` (near-first code removed), `Locales/frFR.lua`, `README.md`,
`CLAUDE.md`, `tools/bench.lua` (`--improve`), tests.

## Delivery phases

Each phase ends with `tools/test.sh` green and one commit.

1. **Solver (US1, US2)**: `Plan.Reposition`, `Plan.Improve`, incumbent in `Plan.Run`/`Search.Run`,
   `Result.kept`; tests first (`tests/solver/improve_spec.lua`); `tools/bench.lua --improve` measures a check
   on a saved 20-quest case (SC-002 on the bench).
2. **Game check (US1, US2)**: `CP.AdaptCheck` (gates of FR-001, FR-004; cache; slicing; trace), ticker and
   arrival events, `CP.Replan(msg, { adapt = true })`, `info.kept` handling, messages with frFR.
3. **Replace the old rule (US3)**: remove `CP.NearbyCheck`, `CP.RouteRules`, `CP.StepLevelOk`,
   `Geo.ApplyNearFirst`, `Geo.StepsReachable`, `Geo.MaxQuestLevel`, `opts.near`, `K.NEARBY_*`, `CP.nearSeen`,
   their tests and strings; the `describe("FR-041 …")` of spec 003 rewritten to the new rule; README and
   CLAUDE.md; note "amended by spec 005" in spec 003 FR-041.
4. **Checks in game (SC-004)** by the maintainer, then `chore(release): 0.3.0`, merge `--no-ff`, tag
   `v0.3.0`, push on request.

## Complexity Tracking

None.
