# Research: Flight point names in the Roadbook steps

## Findings

- **One place builds the activation step**: `Geo.FlightMasterStep(fm)` (`Custom.lua:521`), called by
  `Geo.GameStep` (`Route.lua:426`) with `s.fm`, a facts entry `{ id, node, name, p }` (`Problem.lua:96`):
  `fm.node` is always set. The zone (`AreaName(fm.p.area)`) goes into `task.title` and `fmHub.name`.
- **Every display reads `task.title`**: the Objective button and its chat line (`CP.StepSummary`,
  `CP.StepLine`, `ObjectiveButton.lua`), the steps panel and the map pins' tooltips (`RoadbookPanel.lua`,
  `RoadbookMap.lua:133` through `CP.StepSummary`). One change reaches all of them.
- **`fmHub.name`** is saved (`RoadbookStore.lua:51`), never read for display; kept equal to the title's name.
- **One function names a flight point**: `Geo.NodeName(id)` (`Geo.lua:469`) gives the game's name
  (`Geo.TaxiNames`, from `C_TaxiMap.GetTaxiNodesForMap` on both continents: every node, learned or not, in the
  client language), else OpenMap's name of the node, else "?". It already names the flight steps
  (`Problem.lua:55` → `Plan.Legs` hub names → `Geo.TravelStep`, `Route.lua:63`) and the docks
  (`Geo.DockName`, `Geo.lua:556`, town part of the nearest node within `K.DOCK_TOWN`, else zone, else line).
- **OpenMap's names**: `OpenMap/Data/Forever/FlightData.lua` is generated from the Forever client's tables, in
  English ("The Crossroads, The Barrens"). OpenMap writes the game's names over them in the same table when its
  map opens (`OpenMap/Map/Flights.lua`, `ReadFound`): its map shows the same names as the game's list, the one
  source in the client language. `OM.FlightNodes()` copies them once; the copy only matters after the game's
  name, so it needs no change.
- **The network is OpenMap's**: the game gives the links between flight points only at an open flight map
  (`GetNumRoutes`, `TaxiGetDestX/Y`), never for the nodes not learned, and no length. The client's
  `TaxiNodes` / `TaxiPath` files hold them, but extracting them would duplicate a dependency's data
  (constitution: Dependencies, DRY).
- **Zone**: `AreaName(areaId)` (`QuestData.lua:57`) gives `C_Map.GetAreaInfo` in the client language, else
  "Zone <id>".
- **Observed case**: Les Tarides, Devrak at La Croisée (node 25) and Omusa Thunderhorn at Camp Taurajo
  (node 77), both titled "Activer le vol de Les Tarides"; Reflet-de-Lune, Bunthen (node 63, class node, no
  longer activated since spec 006) and Faustron (node 69).
- **Tests**: `tests/test_class_flight_nodes.lua` gives the pattern (harness session, `OM.FlightNodes` replaced
  at `OpenMapLink.lua`'s load, `env.C_TaxiMap` faked). No test asserts the current activation title.

## Decisions

### Decision: where the name of an activation step is chosen

- **Decision**: `Geo.FlightMasterStep` takes `Geo.NodeName(fm.node)`; when it gives "?", the zone followed by
  the flight master's name in parentheses. The name is computed once and used for the title and
  `fmHub.name`.
- **Rationale**: reuses the one function that names flight points (FR-005), so an activation step and a
  flight step name a flight point the same way; the fallback stays in the one place that builds the step,
  as `Geo.DockName` keeps its own.
- **Alternatives considered**: an optional fallback argument of `Geo.NodeName` (a shared contract changed for
  one caller); a new function for one caller; keeping the zone and adding the flight master only when two
  titles collide (a second rule; the maintainer chose one rule for every activation step).

| Alternative | VII DRY | VIII KISS | VI SOLID | XI Practices | Game Data | Verdict |
|---|---|---|---|---|---|---|
| A. `FlightMasterStep` uses `NodeName`, fallback zone + flight master | ✓ | ✓ | ✓ | ✓ | ✓ | **Chosen** |
| B. `NodeName(id, fallback)` | ✓ | ✗ | ✗ | ✗ | ✓ | Rejected |
| C. New `Geo.FlightPointName(fm)` | ✓ | ✗ | ✓ | ✓ | ✓ | Rejected |
| D. Flight master added only on a collision | ✗ | ✗ | ✓ | ✗ | ✓ | Rejected |

The fallback's format, zone + " (" + flight master + ")", has no word to translate (punctuation only, as
`RoadbookPanel.lua:159`); the prefix stays `L["Activate the flight path of "]`.
