# Data Model: Solver rewrite

Distances in yards, times in seconds, points `{ c, x, y }` (continent, world coordinates).

## Facts (input of `RouteSolver.Plan`)

| Field | Content | Source (game side) |
|---|---|---|
| `player` | level, xp, xpMax, rested, maxLevel, speed (spec 003 FR-021), pos, faction, class, race | game API, learned speed |
| `xpTable` | XP per level (Classic table) | `Data/GameData.lua` |
| `settings` | every Roadbook setting of spec 003 (times, factors, switches) | `UI/Settings.lua` `K.PARAMS` |
| `world` | zones grid and levels, passes, flight nodes (known, dialogue: a class flight point's flight, taken alone) and edges, docks and lines, inns, flight masters, bind point, teleports `{ key, bind, p, cast, cd, ready, charges, reagent }` | `Problem.lua` (`Pb.World`, `Pb.Network`) |
| `quests[id]` | title, qLevel, baseXP, xpNow (game's figure, log only), reqLevel, inLog, complete, `prereq = { all, any }` (kept to the list), exclusive `{…}` | QuestieDB, quest log |
| `steps[i]` | kind (take, obj, skill, turnin, service), quest id, points `{…}` (sampled, spec 003 FR-014; a point inside a dungeon carries its instance), escort, glue, search place index; a skill step: skill, need, have, atPickUp | `Geo.Facts` |
| `steps[i].objective` | kind (kill, loot, use, talk, place, buy), count, sourceItem / needsSource, monsters `{ { level, rank, rate, spawns = {…}, n } }` | QuestieDB, log counts |
| `rules` | near-first rules of spec 003 FR-041, the service first | `Geo.ApplyNearFirst`, service |
| `ban` | skipped transport `{ mode, from, to }` (spec 003 FR-026) | `CP.Replan` |

No field holds a time on the spot, an XP at a level, a level reached or a chosen spot (FR-002).

## Result

| Field | Content |
|---|---|
| `route[i]` | the step (fact step, or added: dungeon visit, teleport, bind, flight master), its point, `endAt`, `travel`, `onSpot`, `wait`, `xp` (rested included), `level`, `legs` |
| `total` | Σ travel + onSpot + wait (FR-004) |
| `xp`, `questXP`, `mobXP`, `levelAtEnd` | totals, rested included |
| `leftOut[j]` | `{ id, code, args }` (contracts/route-solver.md) |
| `warnings[j]` | `{ id, code }`: `order` (a rule dropped, spec 003 FR-039), `objective` (not located) |
| `stats` | evaluations, elapsed time, stopped by (time, evaluations, done) |

## Rules

| Rule | Mandatory | Source |
|---|---|---|
| quest's own order, visits included | yes | spec 003 FR-035, FR-010 |
| source item before its users; escort bound | yes | FR-015, FR-021 |
| prerequisites (all; one of a "one of" group) | yes | spec 003 FR-038, FR-008 |
| required level reached | yes | FR-006 |
| exclusive quests | resolved before the search | FR-009 |
| near-first, service first | yes | spec 003 FR-041, FR-010 |
| a rule closing a cycle | dropped, warning | spec 003 FR-039 |

## Saved Roadbook (state change)

`task.levelWarn` removed by migration (research R8); `step.xp` includes the rested bonus.
