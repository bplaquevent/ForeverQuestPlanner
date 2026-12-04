# Implementation Plan: Saved Data Migrations

**Branch**: `001-saved-data-migrations` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-saved-data-migrations/spec.md`

## Summary

Each set of saved data (the player's data `ForeverQuestPlannerSettings`, the quest log images
`ForeverQuestPlannerDB`, each test bench capture) records its structure version in its own root. A new
pure Lua file, `Migrations.lua` (no game API, like `Solver.lua`), holds the ordered steps of each set and
the engine that applies them to a copy. The game runs it on the live sets when its saved variables are
loaded (`ADDON_LOADED`), commits every set only if all succeed, otherwise keeps a copy of the live data in
a new saved variable `ForeverQuestPlannerBackup` and disables itself, leaving `/fqp reset` and
`/fqp reset all` available. The test bench loads the same file and migrates a capture in memory.

## Technical Context

**Language/Version**: Lua 5.1 (embedded by the WoW client; Lua 5.1 Reference Manual)

**Primary Dependencies**: WoW Classic-era client API (Interface 16001); QuestieDB and OpenMap untouched by
this feature

**Storage**: the client's SavedVariables (`## SavedVariables` of `ForeverQuestPlanner.toc`), written by the
game at logout or reload

**Testing**: `tools/test.sh` (Docker image of `tools/docker/`): `tests/test_*.lua` with the game faked by
`tests/harness.lua`; `luacheck`; `tools/check_imports.lua`

**Target Platform**: Forever server client 1.60.1; test bench `tools/bench.lua` under `lua5.1`

**Project Type**: game addon (single project, files at the repository root, load order = `.toc`)

**Performance Goals**: no step to apply (the usual login): no copy of the data, constant time. With steps:
one deep copy of the live data, once, at login

**Constraints**: nothing reads the saved data before the migration; a function holds at most 200 locals and
60 upvalues; lines of 120 characters at most; every user-visible string through `L[...]`

**Scale/Scope**: three sets of data, a few characters per account, data of a few MB at most; no step is
shipped by this feature (the first one comes with feature 002 "Saved data layout")

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle / rule | Status | How |
|---|---|---|
| I. OWASP | Pass | Input Validation Cheat Sheet: a set's version is read only if it is a positive integer, otherwise the set is taken as invalid data (failed migration, nothing changed). No new tool, no network |
| II. Platform docs | Pass | Saved variables are available from `ADDON_LOADED` of the addon (Blizzard API documentation of the client, event `ADDON_LOADED`, payload `addOnName`); `StaticPopupDialogs` used as by `/fqp reset` today |
| III. Lua 5.1 | Pass | `xpcall` with a closure (Lua 5.1 `xpcall` takes no arguments), `debug.traceback`; no later feature |
| IV. Protocols | Pass | `.toc` format: one more name in `## SavedVariables`; semantic versioning: patch bump |
| V. Reusable components | Pass | Surveyed: AceDB-3.0 (defaults, profiles, no versioned steps) and the dependencies (none offers migrations). Not worth a library for ~60 lines; see research.md R1 |
| VI. SOLID | Pass | SRP: `Migrations.lua` = steps and engine (no game, no saved globals); `SavedData.lua` = the saved globals (read, commit, copy, erase); `Events.lua` = telling the player and commands. OCP: a structure change adds a step to a list, no code changes elsewhere |
| VII. DRY | Pass | One list of steps for the game and the bench; the current version of a set is derived from its steps (no separate constant); `K.BENCH_VERSION` removed in favour of it; `learnedVersion` dropped |
| VIII. KISS | Pass | One version per set, in the set; one engine; the copy as one saved variable |
| IX. Light hexagonal | Pass | The engine and steps are pure (testable and run by the bench without the game); no interface added (single implementation) |
| X. Known architectures | Pass | Database schema migrations (Flyway, Rails): numbered forward-only steps, version stored with the data, applied in a transaction; file formats carrying their version in their header |
| XI. Project practices | Pass | Same structure as `Solver.lua` (pure file in the `.toc`, loaded by `tools/bench.lua`); popups and reload as `/fqp reset` |
| Dependencies | Pass | Not touched |
| Game Data | Pass | No game data list |
| Saved Data Migrations | Deviation (justified): see Complexity Tracking | This feature is the mechanism; it ships no structure change of the sets' contents. The transition clause is removed afterwards by a PATCH amendment (`/speckit-constitution`) |
| Code Rules | Pass | `Migrations.lua` starts with `local _, ns = ...`, exports `ns.Migrations`; step errors are caught by the engine and told by the caller (the "call that tells its own message" case); no luacheck rule disabled |
| Language | Pass | Code, keys and artifacts in English; French in `Locales/frFR.lua` |
| Workflow | Pass | Tests in `tests/test_migrations.lua`; `.toc` patch bump; `README.md` (reset available while disabled); branch `001-saved-data-migrations` |

Post-design re-check: Pass (no deviation; Complexity Tracking empty).

## Project Structure

### Documentation (this feature)

    specs/001-saved-data-migrations/
    ├── plan.md              # This file
    ├── research.md          # Phase 0: decisions and alternatives × principles
    ├── data-model.md        # Phase 1: sets, versions, kept copy, states
    ├── quickstart.md        # Phase 1: validation scenarios
    ├── contracts/
    │   └── saved-data.md    # Phase 1: Migrations module, step contract, login and commands
    └── tasks.md             # Phase 2 (/speckit-tasks)

### Source Code (repository root)

    ForeverQuestPlanner.toc   # Migrations.lua before SavedData.lua; ForeverQuestPlannerBackup; version bump
    Migrations.lua            # NEW: ns.Migrations: sets, steps, Current, Run, Copy (pure Lua)
    SavedData.lua             # CheckDataVersion replaced by PrepareSaved; roots stamped; backup; EraseData
    QuestLog.lua              # quest log images root through SavedData (stamped)
    Problem.lua               # capture stored through SavedData.SaveCapture; K.BENCH_VERSION removed
    Events.lua                # ADDON_LOADED; messages; popup "former data"; reset while disabled
    Locales/Locales.lua, Locales/frFR.lua   # new strings
    .luacheckrc               # global ForeverQuestPlannerBackup
    tools/bench.lua           # loads Migrations.lua, migrates the capture in memory, refuses a newer one
    tests/harness.lua         # fires ADDON_LOADED before PLAYER_LOGIN
    tests/test_migrations.lua # NEW: engine, login, failure, copy, newer, captures
    tests/test_saved_data.lua # version-number cases moved out; reset tests adapted
    CLAUDE.md, README.md

**Structure Decision**: single project at the repository root, the addon's existing layout; the new file
follows the `Solver.lua` pattern (pure Lua, in the `.toc`, also loaded by `tools/bench.lua`).

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Form of the saved data changed under the transition clause (`ForeverQuestPlannerDB.dataVersion` added, `learnedVersion` no longer written, new saved variable `ForeverQuestPlannerBackup`) | the mechanism's own version stamps and kept copy (FR-001, FR-007) | no stamp: FR-001 unmet; a copy inside the settings: see research.md R7 |
