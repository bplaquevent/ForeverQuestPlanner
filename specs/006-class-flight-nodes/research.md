# Research: Class flight nodes and flight masters activated out of turn

## Findings

- **One reading point for known flight nodes**: `Geo.KnownNodes()` (`Geo.lua:476`) turns OpenMap's
  `flightsKnown` (filled only when a flight map opens) into node ids. Every user reads it: the solver's facts
  (`Pb.Network`, `Problem.lua:49`, flag `known` of `w.nodes`, then `Network.KnownStart` and
  `Search.UnknownFlightMasters`), a saved route's network (`Geo.NetFor`, `Route.lua:84`), a step done
  (`CP.StepDone`, `Roadbook.lua:146`), landing (`KnownFlights` → `CP.CheckLanding`), and `TaxiCount`.
- **OpenMap already gives the class**: `OM.FlightNodes()[id].class` ("the one class it flies"), already used by
  `Geo.NodeUsable` (faction and class). Paths are directed (`World.lua:42`, `Network.FlightDists`): the druid
  path 63 → 22 is one way.
- **The count must stay "learned at a flight map"**: `TaxiCount` drives the panel warning "no flight master
  recorded (open a flight map)" (`RoadbookPanel.lua:181`, `info.taxi`); a class node must not hide it.
- **Following a class flight needs no change**: take-off is `PLAYER_CONTROL_LOST` + `UnitOnTaxi`
  (`Events.lua:184`), with no chosen node (`CP.taxiChosen` nil: no wrong-destination check, `CP.TakeOff`);
  landing is checked against `KnownFlights()`, which will hold the class node. To check in game (SC-003).
- **A saved activation step for a class node**: `CP.FocusNext` skips every step `CP.StepDone` reports done
  (`Roadbook.lua:289`), so FR-004 follows from FR-001.
- **Out-of-turn activation**: `STEP_EVENTS.fm` runs for the focused step only; `CP.AheadCheck` keeps
  `K.AHEAD_KINDS` = take/obj/turnin (with a quest id) and replans. A step done that is not followed is handled
  by `CP.SkipStep` as `Geo.MarkDone(s)` then `CP.RefreshButton()` and `Refresh()` (`Roadbook.lua:956-972`).
- **Solver untouched**: the solver reads `known` from the facts, so the saved cases of `tools/cases/` keep
  their routes. The capture of 2026-12-08 was taken before the fix (node 63 `known = nil`), hence SC-001
  asks for a capture taken after it.
- **Observed case** (Kaiju-Gozu, Tauren druid level 10): Bunthen Plainswind is OpenMap node 63 "Nighthaven,
  Moonglade", Horde, class `DRUID`, one path 63 → 22 (Thunder Bluff) at no cost; his dialogue offers that
  flight and never opens the flight map. Faustron is node 69 "Moonglade", a regular Horde flight master.

## Decisions

### Decision 1: where a class node becomes known

- **Decision**: `Geo.KnownNodes` adds the nodes with a `class` that `Geo.NodeUsable` accepts; the count
  (`TaxiCount`) stays the learned ones.
- **Rationale**: the one place every user reads; the rule comes from OpenMap's data (Game Data, FR-006).
- **Alternatives considered**: the solver's facts (the rule needed again for `CP.StepDone` and landing, the
  facts and saved cases change); a list in `Data/Supplements.lua` (the source gives the value); writing into
  OpenMap's `flightsKnown` (modifies a dependency's data).

| Alternative | II | VII DRY | VIII KISS | IX | Game Data | Dependencies | Verdict |
|---|---|---|---|---|---|---|---|
| A. `Geo.KnownNodes` adds the usable class nodes; count = learned only | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **Chosen** |
| B. Solver treats class nodes (class added to facts) | ✓ | ✗ | ✗ | ✓ | ✓ | ✓ | Rejected |
| C. List of class nodes in `Data/Supplements.lua` | ✓ | ✓ | ✓ | ✓ | ✗ | ✓ | Rejected |
| D. Write the class nodes into OpenMap's `flightsKnown` | ✗ | ✓ | ✓ | ✓ | ✓ | ✗ | Rejected |

### Decision 2: flight master activated out of turn

- **Decision**: on `TAXIMAP_OPENED`, next frame, every activation step of the Roadbook not done and not
  followed whose node is known is marked done, then the button and the window are refreshed.
- **Rationale**: reuses `CP.StepDone`; the shape of `CP.SkipStep` for a step done that is not followed;
  next frame so that OpenMap's own handler of the event has recorded the node, whatever the order.
- **Alternatives considered**: `fm` in `K.AHEAD_KINDS` (a whole recomputation for a step done, and the step has
  no quest id); every event sent to every step (changes the rule "only the followed step's event").

| Alternative | VI | VII | VIII KISS | XI | Risk | Verdict |
|---|---|---|---|---|---|---|
| A. Mark done on the next frame | ✓ | ✓ | ✓ | ✓ | Low | **Chosen** |
| B. `fm` in `K.AHEAD_KINDS` | ✓ | ✓ | ✗ | ✓ | Medium | Rejected |
| C. Every event to every step | ✗ | ✓ | ✗ | ✗ | High | Rejected |
