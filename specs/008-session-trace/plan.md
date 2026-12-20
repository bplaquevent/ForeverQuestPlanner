# Implementation Plan: Session trace for analysis

**Branch**: `008-session-trace` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/008-session-trace/spec.md`

## Summary

The trace of `/fqp trace` moves into a store of its own (`Trace.lua`): entries are tab-separated strings, the
current trace is bounded (5000 entries, batch drop of the oldest 10 %), a window offers a reload at 80 %, and a
load after a full session rotates it into the previous trace (logrotate). Sources of entries live apart
(`TraceEvents.lua`): positions sampled while moving, a list of game events reduced to their numbers, objective
progress from the quest log capture, and the player's actions in the addon; `Geo.Trace` keeps feeding the
Roadbook's entries. A settings migration moves the former trace into the previous slot. Outside the game,
`tools/trace.lua` writes an anonymised Markdown report, and the project skill `fqp-trace` tells how to analyse
it. Findings and alternatives: [research.md](research.md); structure: [data-model.md](data-model.md); format:
[contracts/trace-format.md](contracts/trace-format.md).

## Technical Context

**Language/Version**: Lua 5.1 (World of Warcraft Classic-era client 1.60.1, Interface 16001)

**Primary Dependencies**: none added (game API: events, `C_Map`, `UnitXP`, `UnitGUID`, `StaticPopupDialogs`,
`ReloadUI`, `C_Timer`)

**Storage**: `ForeverQuestPlannerSettings.chars[char].trace = { current, previous }`; settings migration 2 → 3

**Testing**: `tests/test_*.lua` with `tests/harness.lua`; busted specs `tests/tools/*_spec.lua`; `tools/test.sh`

**Target Platform**: the Forever server's game client; the tool on the maintainer's computer (Lua 5.1)

**Project Type**: game addon and a command-line tool

**Performance Goals**: under 0.1 ms per entry on average (SC-002); one hour of play ≤ 2500 entries (SC-001)

**Constraints**: saved data written by the game only at reload or logout; Lua limits (functions in `ns.Trace`);
lines ≤ 120 characters

**Scale/Scope**: two new addon files, one tool, one skill, calls added in six files, one migration step

## Constitution Check

*GATE: passes before research and after design.*

| Principle / rule | Compliance |
|---|---|
| I OWASP | Logging Cheat Sheet: no other people's data (event strings dropped, NPCs by id, never a player), off by default, local only. Deserialization Cheat Sheet: the tool loads the saved file in an empty environment |
| II Platform docs | Game events, `C_Map`, `UnitXP`, `UnitGUID`, `StaticPopupDialogs`, `ReloadUI`, `C_Timer`; events registered with `pcall` |
| III Lua 5.1 | Strings and tables; functions in `ns.Trace` (limits of locals and upvalues) |
| IV Protocols | Conventional Commits; `feat` → 0.4.0; Markdown report |
| V Reusable components | Reuses `Settings`, `PlayerPos`, `LogQuests`, `StaticPopupDialogs`, the bench's way of loading the file; no logging library fits an addon's saved data |
| VI SOLID | Store (`Trace.lua`), sources (`TraceEvents.lua`), report (`tools/trace.lua`) apart |
| VII DRY | One store; `Geo.Trace` forwards to it; one event list `K.TRACE_EVENTS`; objectives read from `LogQuests` |
| VIII KISS | Strings, batch drop, two slots; no compression, no file splitting |
| IX Hexagonal | Store logic testable with the game faked; the tool is pure Lua |
| X Known architectures | logrotate: size-triggered rotation, two generations |
| XI Project practices | Popup like `FQP_RESET`; tool like `tools/bench.lua`; tickers started at `PLAYER_LOGIN` |
| Dependencies | none added |
| Game Data | `K.TRACE_EVENTS` is the addon's configuration (API event names), not game data |
| Saved data | Migration step 2 → 3 with its test; the former trace kept |
| Code rules | Imports at the top, `Guard` around handlers, `L[...]` for the window and messages, lines ≤ 120 |
| Tests | Every acceptance scenario tested before its code |

### Decision D1: where the trace lives

| Alternative | VI SOLID | VII DRY | VIII KISS | XI | Verdict |
|---|---|---|---|---|---|
| A. `Trace.lua` (store) after `SavedData.lua`; `TraceEvents.lua` (sources) just before `Events.lua`; `Geo.Trace` forwards | ✓ | ✓ 14 callers unchanged | ✓ | ✓ as `QuestTags.lua` | **Chosen** |
| B. Everything in `Route.lua` / `Events.lua` | ✗ | ✓ | ✗ | ✗ | Rejected |
| C. Sources on the addon's event frame | ✗ | ✓ | ✓ | ✗ | Rejected |

### Decision D2: form of an entry

| Alternative | Size | Cost per entry | Tool | Verdict |
|---|---|---|---|---|
| A. One tab-separated string | ~60–100 bytes | one `table.concat` | split on tabs | **Chosen** |
| B. One table per entry | ~3× | a table | direct | Rejected (size) |
| C. Columns | smallest | complex drop and rotation | complex | Rejected (KISS) |

### Decision D3: bound, drop, rotation

Batch drop of the oldest `K.TRACE_DROP` (10 %) past `K.TRACE_MAX` (5000) with one `dropped` mark; popup
`FQP_TRACE_FULL` at `K.TRACE_WARN` (80 %) and again at a drop; rotation at `PLAYER_LOGIN` when the current trace
is past the warning threshold, else a `reload` mark (logrotate).

## Project Structure

### Documentation (this feature)

```text
specs/008-session-trace/
├── spec.md
├── plan.md                  # This file
├── research.md              # Findings and decisions
├── data-model.md            # Saved structure, kinds, migration, states
├── contracts/trace-format.md  # Entry grammar and tool interface
├── quickstart.md            # In-game check
├── checklists/requirements.md
└── tasks.md                 # /speckit-tasks
```

### Source Code (repository root)

```text
Trace.lua                  # new, after SavedData.lua: ns.Trace store, marks, bound, rotation, popup
TraceEvents.lua            # new, just before Events.lua: event frame, position ticker, enrichers, objective progress
ForeverQuestPlanner.toc    # the two files
Route.lua                  # Geo.Trace forwards to ns.Trace
RoadbookStore.lua          # plan entries at freeze
ObjectiveButton.lua, RoadbookPanel.lua, RoadbookMap.lua, UI/Settings.lua  # ns.Trace.Action calls
Events.lua                 # /fqp trace commands, Trace start at PLAYER_LOGIN, stats at PLAYER_LOGOUT, commands traced
Migrations.lua             # settings step 2 -> 3
Locales/frFR.lua           # window and messages
tools/trace.lua            # new: report
.claude/skills/fqp-trace/SKILL.md  # new: analysis procedure
tests/test_trace.lua, tests/test_trace_events.lua, tests/test_migrations.lua, tests/tools/trace_spec.lua
CLAUDE.md, README.md       # file table; /fqp trace
```

**Structure Decision**: one file per concern, as the project does for the quest tags (`QuestTags.lua`); the tool
beside `tools/bench.lua`; the skill beside the spec-kit skills.

## Complexity Tracking

None: no violation of the constitution.
