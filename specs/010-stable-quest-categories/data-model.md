# Data Model: Stable quest categories

Nothing is saved: every shape below is worked out at display.

## Category

| Field | Content |
|---|---|
| `kind` | "dungeon", "raid", "pvp", "prof", "class", "event", "zone"; "done" in the Roadbook tab only |
| `name` | place, "Professions", "Class", "Seasonal", zone or "No zone"; nil for "done" |
| `key` | kind, ":" and name: identity of the category, also its folding key |
| `quests` | its quests |

## Rule (`QuestAnalysis.lua`)

- `QuestCategory(kind, place, isProf, isClass, isEvent, zone)` -> kind, name. Pure; the first that applies:
  1. `kind` -> kind, `place` or the name of the type;
  2. `isProf` -> "prof", "Professions";
  3. `isClass` -> "class", "Class";
  4. `isEvent` -> "event", "Seasonal" (R9);
  5. "zone", `zone` or "No zone".
- `LogCategory(q)`: a captured quest. Type and place by `LogKind`; profession and class by its game category or
  QuestieDB, as `Analyze` reads them (one shared local function); zone: `q.zone`, its game category.
- `IdCategory(id)`: a quest out of the log. Type and place by `IdKind`; profession and class by QuestieDB; zone: R2.
- Available entries: `QuestCategory(e.kind, e.instance or e.area, e.isProf, e.isClass, false, e.area or e.starterZone)`
  (the scan leaves the event quests out).

## Grouping (`QuestAnalysis.lua`)

- `GroupByCategory(quests, categoryOf)` -> categories in the order met, each with its quests in the order given.
- `CompareCategories(x, y)`: order of the three tabs (R5), for `table.sort`.

## `Analyze()` result

- `count`, `abandon`: unchanged. A complete quest is never recommended for abandoning, as today.
- `categories`: every quest of the log, sorted by `CompareCategories`; in a dungeon, raid or PvP category, by level.
- Removed: `turnIn`, `groups`, `instances`, `later`, and the constant `K.LATER_GAP`.

## Roadbook tab (`Custom.lua`)

- `Geo.ListCategory(it)`: "done" when turned in, else `LogCategory(it.log)` or `IdCategory(it.id)`.
- `Geo.RoadbookCategories(quests)`: same result shape and same order of the quests in a category as today.

## Display

- `Geo.CategoryTitle(kind, name)`: "Dungeon: X" with its level range, a zone with its level range, or the name alone
  (professions, class). The same title in the three tabs.
- `Geo.TurnInLine(id, q)`: whom to turn in to, then the profession level missing (`Geo.SkillNeed`).
- Colours: "prof" takes the colour of "class"; "singles" and "later" removed; "turnin" stays for "Around me".
