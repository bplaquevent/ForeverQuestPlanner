# Data Model: Roadbook computation checks

The checks build these fixtures. No saved data changes.

## Problem `P` (given to the solver)

- `k`: the constants, from the addon's own `ns.Problem.Constants` (research R3).
- `player`: `level`, `xp`, `xpMax`, `rested`, `maxLevel`, `xpNeeded`, `speed`, `pos`, `settings`
  (`noHearth`, `noRecallSpells`, `noFMDetour`, `noElite`).
- `world`: `nodes`, `edges`, `docks`, `links`, `passes`, `zoneAt`, `zones`, `inns`, `fms`, `recall`,
  `bind`.
- `quests[id]`: `qLevel`, `baseXP`, `xpNow`.
- `custom`: `steps`, `pred`, `tasks`, `first`.
- `ban`: `mode`, `from`, `to`.

## Step (solver)

`kind`, `p` {`c`, `x`, `y`}, `work`, `xp`, `id`, `ci`, `ti`, `glueTo`, `reqLevel`, `obj` {`kind`,
`fixed`, `count`, `kills`, `mobLevel`, `elite`, `rate`}, `spots`, `members`, `escort`.

## Task (game)

`id`, `kind` (`take`, `do`, `turnin`), `xp`, `remaining`, `reqLevel`, `skillNeed`, `targets`, `stops`,
`order`, `pres`, `warn`, `levelWarn`, `orderWarn`.

## Result `res` (of an evaluation)

`time`, `at[]`, `travel[]`, `levels[]`, `stepXP[]`, `rawXP[]`, `legs[]`, `nets[]`, `binds[]`,
`violations[]` {`i`, `kind` (`level`, `recall`), `ci`}, `xp`, `mobXP`, `questXP`.

## Labels

- A describe is named `FR-0xx <short statement>`.
- `[OQ-0xx]` or `[KD-00x]` is appended when the behaviour it pins is under an open question or a known
  defect.
