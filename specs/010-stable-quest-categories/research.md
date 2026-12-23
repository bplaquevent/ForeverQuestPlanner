# Research: Stable quest categories

## R1. The zone of a quest of the log

- **Decision**: its game category, the line the game's quest log files it under (captured as `zone`), no longer the map
  of `GetQuestUiMapID` (`mapZone`) first.
- **Rationale**: chosen by the maintainer (FR-004). In the logs saved on 2026-12-23, every quest has one.
  Quests 1434 and 1435 are under Désolace in the game's log and under Orgrimmar by the map.
- **Alternatives considered**: `mapZone` or QuestieDB (both differ from the game's log for these two quests).
- **Checked in game** (maintainer, 2026-12-23): it stays the same once the quest is ready to turn in.

## R2. The zone of a quest out of the log

- **Decision**: QuestieDB's `zoneOrSort` when it is a zone, else the zone of the quest giver (`GiverText`), as today.
- **Rationale**: the game category exists only for a quest of the log. A quest keeps its category at the pick-up for 145
  of 149 saved quests; the others: 1434 and 1435 (R1), 6962 and 6964 ("Saisonnier" in the game, no zone in QuestieDB:
  the giver's), which R9 settles since.
- **Alternatives considered**: a supplement row for each quest that differs (a hand-written list, forbidden);
  learning the game category in game (saved data for 4 quests in 149).

## R3. Dungeon recognised by the map

- **Decision**: `LogKind` no longer reads `isInstance`: a quest is a dungeon one by the game's tag, by QuestieDB's
  instance (`instanceName`) or by a game category naming an instance.
- **Rationale**: beyond those, `isInstance` only adds the type of the quest's map, which may follow the step in
  progress: the type, and so the category, could change (FR-005).
- **Consequence**: a quest without tag, unknown to QuestieDB and whose game category is no known instance is filed
  under it; its badge and its export no longer say dungeon.
- **Alternatives considered**: keep it (FR-005 not ensured); ignore it for the category only (two rules for one fact).

## R4. Order of the rule

- **Decision**: type and place, Professions, Class, zone, "No zone" (FR-003), under every filter.
- **Rationale**: the order of the Quest log tab. The Available tab put Class and Professions first, and filed those
  quests by place under its zone, dungeon and PvP filters.
- **Consequence**: in the Available tab, a class quest done in a dungeon moves under the dungeon; a tagged quest
  outdoors gets the category of its type; "Other" becomes "No zone".

## R5. Order of the categories

- **Decision** (maintainer, 2026-12-24, after the in-game check): one order in the three tabs: class, seasonal, zones,
  dungeons, raids, PvP, professions; then by name. "Turned in" first in the Roadbook tab.
- **Rationale**: the former order (the most quests first) mixed the class with the zones, and moved a category when
  its number of quests changed. One comparison (`CompareCategories`) serves the three tabs (VII DRY).
- **Alternatives considered**: the most quests first (above); the order of the game's quest log (says nothing of the quests
  out of the log); by zone level (cities have none).

## R6. `Analyze` and the Roadbook tab

- **Decision**: `Geo.RoadbookCategories` no longer calls `Analyze`.
- **Rationale**: it needed only the categories. The marks "to abandon" are worked out by `Geo.ToAbandon` when needed,
  and cleared at each quest event and level gained (`Events.lua`).

## R7. What the removed categories told

- "To turn in": whom to turn in to and the profession level missing. One line, `Geo.TurnInLine`, shown in the Quest
  log and Roadbook tabs (the latter only said "ready to turn in").
- "Doable single quests": the zone, now the title of the category.
- "Later - level too high": the level of the quest is already in its title.

## R8. Branch 009, not merged

- It changes `Custom.lua`, `Planner.lua`, `README.md` and `CLAUDE.md` too. The second branch merged takes `main`
  first and runs every test again; its version follows the first one's.

## R9. Seasonal quests

- **Decision**: a type of its own, "event", titled "Seasonal", recognised by QuestieDB's quest category
  (`ns.SORT_EVENT`, already used to leave these quests out of the Available tab); after the class, before the zone.
- **Rationale**: no new list, and no test on the game's word. Checked in game on 2026-12-24: quest 6962 has the sort -22.
  The quests of an event get the same category in the log and out of it (6962 and 6964 were under their giver's zone).
- **Alternatives considered**: the header of the game's quest log (a word for each language, and only for a quest of
  the log); one category for each event (names to write by hand).
