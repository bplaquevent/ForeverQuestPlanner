# Contract: ns.RouteSolver (the game's only entry to the solver)

| Function | Called by | Gives |
|---|---|---|
| `Plan.Run(facts, ctx)` | `Route.lua` `Geo.Solve` (in the computation's coroutine) | Result (data-model.md) |
| `Plan.Travel(world, net, level, a, b)` | `Services.lua` `Geo.NearestService`, `Geo.lua` `RouteText` | seconds, the way (walk or legs) |
| `Plan.Legs(world, net, level, a, b)` | `Route.lua` `Geo.LegSteps` | boarding steps of a leg |
| `Plan.Network(world, known, speed, ban)` | `Problem.lua` `Geo.Net` | network |
| `Plan.QuestXP(quest, level, maxLevel)` | `QuestData.lua` `DBXP`, UI tabs | XP at that level |
| `Plan.LevelReach(facts)` | `Custom.lua` chain check | highest level reachable per quest |

`ctx` = `Context.New{ clock, pause, seed, maxTime = 30, maxEvals = 40000 }` (research R3).

## Codes of left-out quests

| Code | Args | Text (`L`, frFR in `Locales/frFR.lua`) |
|---|---|---|
| `level` | need, reach | "level %d required to pick up (at most %d reached)" |
| `needs` | quest id | "needs %s" |
| `excluded` | quest id | "excluded by %s" |
| `order` | — | "order rules cannot be met" |

The reasons found before the solver (spec 003 FR-008) keep their texts, given by the game side.
