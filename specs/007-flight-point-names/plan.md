# Implementation Plan: Flight point names in the Roadbook steps

**Branch**: `007-flight-point-names` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/007-flight-point-names/spec.md`

## Summary

The step that activates a flight master is built in one place, `Geo.FlightMasterStep` (`Custom.lua`), which
titles it by the zone of the flight master. It takes instead the name of its flight point from `Geo.NodeName`,
the function that already names the flight steps and the docks (the game's name in the client language, else
OpenMap's); when it gives none, the zone with the flight master's name. Every display reads that title, so the
steps panel, the map pins and the Objective button follow. Flight and transport steps are not changed; tests
fix their naming. The solver and the saved data are untouched. Findings and alternatives:
[research.md](research.md).

## Technical Context

**Language/Version**: Lua 5.1 (World of Warcraft Classic-era client 1.60.1, Interface 16001)

**Primary Dependencies**: OpenMap (flight nodes, through `ns.OM`), QuestieDB

**Storage**: no change of the saved data structure (no migration); saved titles stay until the next computation

**Testing**: `tests/test_*.lua` with `tests/harness.lua`; `tools/test.sh` in Docker; `tools/bench_compare.sh`

**Target Platform**: the Forever server's game client

**Project Type**: game addon

**Performance Goals**: one lookup of a cached name per activation step (no new cost)

**Constraints**: Lua limits (200 locals, 60 upvalues); lines of 120 characters at most

**Scale/Scope**: one function changed (`Custom.lua`) and one new test file

## Constitution Check

*GATE: passes before research and after design.*

| Principle / rule | Compliance |
|---|---|
| I OWASP | No input, exposure or supply chain change: not applicable |
| II Platform docs | `C_TaxiMap.GetTaxiNodesForMap` (the game's names), already used; OpenMap's documented node data |
| III Lua 5.1 | Plain string operations; no new local near the limits |
| IV Protocols | Conventional Commits; version bump `fix` → 0.3.1 at release |
| V Reusable components | Reuses `Geo.NodeName`, `AreaName`; no extraction of the client's files (duplicate of OpenMap's data) |
| VI SOLID | `Geo.NodeName` names a node; `Geo.FlightMasterStep` builds the step and its fallback |
| VII DRY | One function names a flight point for the three kinds of steps (FR-005) |
| VIII KISS | One function changed, no new function, no saved data change |
| IX Hexagonal | Solver untouched; the title is built on the game side |
| X Known architectures | Like a host name shown instead of the network it sits in, with an address as fallback |
| XI Project practices | Same reading of node names as the flight steps and the docks (`Geo.DockName` falls back in its own place) |
| Dependencies | OpenMap read through `ns.OM` only |
| Game Data | Names from the game, else OpenMap: no hand-written list |
| Saved data | No structure change, no migration |
| Code rules | Imports unchanged; no new `L[...]` key (the fallback adds punctuation only) |
| Tests | Every acceptance scenario tested before the code |

### Decision: where the name of an activation step is chosen

| Alternative | VII DRY | VIII KISS | VI SOLID | XI Practices | Game Data | Verdict |
|---|---|---|---|---|---|---|
| A. `Geo.FlightMasterStep` takes `Geo.NodeName(fm.node)`; when it gives "?", zone + " (" + flight master + ")"; computed once, used for the title and `fmHub.name` | ✓ | ✓ | ✓ | ✓ | ✓ | **Chosen** |
| B. `Geo.NodeName(id, fallback)` gets an optional fallback | ✓ | ✗ shared contract changed for one caller | ✗ two jobs | ✗ | ✓ | Rejected |
| C. New `Geo.FlightPointName(fm)` | ✓ | ✗ a function for one caller | ✓ | ✓ | ✓ | Rejected |
| D. Keep the zone, add the flight master only when two titles collide | ✗ a second rule | ✗ needs the other steps | ✓ | ✗ | ✓ | Rejected (one rule, maintainer's choice) |

## Project Structure

### Documentation (this feature)

```text
specs/007-flight-point-names/
├── spec.md
├── plan.md              # This file
├── research.md          # Findings and decision
├── quickstart.md        # In-game check (SC-001, SC-003)
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

No `data-model.md` (no change of the saved data) and no `contracts/` (no interface outside the addon).

### Source Code (repository root)

```text
Custom.lua                          # Geo.FlightMasterStep: flight point name, fallback zone + flight master
tests/test_flight_point_names.lua   # new: User Stories 1 and 2
```

**Structure Decision**: the existing function that builds the step, as the project's practice (constitution
XI); `CLAUDE.md` and `README.md` unchanged (no new function, file of the addon, command or setting).

## Complexity Tracking

None: no violation of the constitution.
