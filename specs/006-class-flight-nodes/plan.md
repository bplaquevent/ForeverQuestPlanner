# Implementation Plan: Class flight nodes and flight masters activated out of turn

**Branch**: `006-class-flight-nodes` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/006-class-flight-nodes/spec.md`

## Summary

One rule, in the one place that says which flight nodes are known: a node OpenMap's data restricts to one
class counts as known to a character it is usable by (`Geo.NodeUsable`), without being learned. All users
follow (no activation step, routes may fly it, saved step done, landing recognised). The count of learned
nodes stays the learned ones only. Second, when a flight map opens, the activation steps of the Roadbook
other than the followed one whose node is now known are marked done, on the next frame (after OpenMap's own
handler of the same event has recorded the node). Findings and alternatives: [research.md](research.md). A class flight started by a dialogue is covered by a check of `CP.TakeOff` without a chosen destination (T005) and by quickstart step 3 in game.

## Technical Context

**Language/Version**: Lua 5.1 (World of Warcraft Classic-era client 1.60.1, Interface 16001)

**Primary Dependencies**: OpenMap (flight nodes, learned flights, through `ns.OM`), QuestieDB

**Storage**: no change of the saved data structure (no migration)

**Testing**: `tests/test_*.lua` with `tests/harness.lua`; `tools/test.sh` in Docker; bench `tools/bench.lua`
and `tools/bench_compare.sh`

**Target Platform**: the Forever server's game client

**Project Type**: game addon

**Performance Goals**: one pass over about 74 flight nodes per change of the learned list (cached as today)

**Constraints**: Lua limits (200 locals, 60 upvalues): new functions are fields of `Geo` / `CP`; lines of 120
characters at most

**Scale/Scope**: two small changes (`Geo.lua`, `Roadbook.lua`) and their tests

## Constitution Check

*GATE: passes before research and after design.*

| Principle / rule | Compliance |
|---|---|
| I OWASP | No input, exposure or supply-chain change: not applicable |
| II Platform docs | OpenMap's own documented field (`FlightData.lua` header: "the one class it flies"); WoW events `TAXIMAP_OPENED`, `C_Timer.After` |
| III Lua 5.1 | Plain tables and loops; no new local count near the limits (functions of `Geo` / `CP`) |
| V Reusable components | Reuses `Geo.NodeUsable`, `Geo.KnownNodes`, `CP.StepDone`, `Geo.MarkDone`, `CP.RefreshButton`, `Refresh` |
| VI SOLID | Single responsibility kept: `KnownNodes` says what is known, the following code says what is done |
| VII DRY | The class rule lives once (`Geo.KnownNodes`); no second test elsewhere |
| VIII KISS | Two small changes; the solver and the saved data are untouched |
| IX Hexagonal | Solver unchanged (pure Lua); the rule is on the game side where OpenMap is read |
| X Known architectures | Like a UNIX group membership granted by the class, not by an action |
| XI Project practices | Same shape as `CP.SkipStep` for a step done that is not followed |
| Dependencies | OpenMap reached through `ns.OM` only; its data read, never written |
| Game Data | No hand-written list: the class comes from OpenMap's data (FR-006) |
| Code rules | Imports unchanged or added at the top; strings through `L[...]` (none new expected) |
| Tests | Each scenario has its test before the code |

### Decision 1: where a class node becomes known

| Alternative | II | VII DRY | VIII KISS | IX | Game Data | Dependencies | Verdict |
|---|---|---|---|---|---|---|---|
| A. `Geo.KnownNodes` adds the usable class nodes; count = learned only | ✓ | ✓ one place, every user follows | ✓ ~6 lines | ✓ | ✓ | ✓ | **Chosen** |
| B. Solver: `Network.KnownStart` / `UnknownFlightMasters` treat class nodes (class added to facts) | ✓ | ✗ `CP.StepDone` and landing need the rule again | ✗ facts, solver, cases change | ✓ | ✓ | ✓ | Rejected |
| C. List of class nodes in `Data/Supplements.lua` | ✓ | ✓ | ✓ | ✓ | ✗ the source gives the value | ✓ | Rejected |
| D. Write the class nodes into OpenMap's `flightsKnown` | ✗ | ✓ | ✓ | ✓ | ✓ | ✗ dependency data modified | Rejected |

### Decision 2: flight master activated out of turn

| Alternative | VI | VII | VIII KISS | XI | Risk | Verdict |
|---|---|---|---|---|---|---|
| A. On `TAXIMAP_OPENED`, next frame: every activation step not done and not followed whose node is known is marked done, then button and window refreshed | ✓ | ✓ reuses `CP.StepDone` | ✓ one function | ✓ `CP.SkipStep` shape | Low | **Chosen** |
| B. Add `fm` to `K.AHEAD_KINDS` (`CP.AheadCheck`) | ✓ | ✓ | ✗ a whole recomputation (`CP.Replan`) for a step done; needs a quest id the step lacks | ✓ | Medium | Rejected |
| C. Send every game event to every step, not only the followed one | ✗ | ✓ | ✗ | ✗ changes the rule "only the followed step's event" for all kinds | High | Rejected |

Next frame (`C_Timer.After(0, …)`) rather than a fixed delay: every handler of the event, OpenMap's
`OnTaxiMap` included, has run by then, whatever the order of registration.

## Project Structure

### Documentation (this feature)

```text
specs/006-class-flight-nodes/
├── spec.md
├── plan.md              # This file
├── research.md          # Findings and decisions
├── quickstart.md        # In-game check (SC-003)
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

No `data-model.md` (no change of the saved data) and no `contracts/` (no interface outside the addon).

### Source Code (repository root)

```text
Geo.lua                              # Geo.KnownNodes: class nodes known to their class
Roadbook.lua                         # CP.FlightPathsLearned, called from CP.OnGameEvent
tests/test_class_flight_nodes.lua    # new: User Story 1
tests/test_step_events.lua           # User Story 2 checks added
CLAUDE.md                            # file table
```

**Structure Decision**: the existing files that already own the behaviour, as the project's practice
(constitution XI); no new file of the addon.

## Complexity Tracking

None: no violation of the constitution.
