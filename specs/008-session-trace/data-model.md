# Data Model: Session trace for analysis

## Saved structure (per character)

`ForeverQuestPlannerSettings.chars[<char>]`:

| Field | Type | Meaning |
|---|---|---|
| `traceOn` | `true` or nil | trace on (unchanged; off by default) |
| `trace.current` | array of entry strings | the session going on, at most `K.TRACE_MAX` entries |
| `trace.previous` | array of entry strings | the session before the last rotation |
| `roadbookTrace` | — | removed by the migration step 2 → 3 |

Constants (`K`, `Trace.lua` / `TraceEvents.lua`): `TRACE_MAX` = 5000, `TRACE_WARN` = 0.8, `TRACE_DROP` = 0.1,
`TRACE_POS_TICK` = 1 s, `TRACE_POS_EVERY` = 5 s, `TRACE_POS_YARDS` = 20, `TRACE_EVENTS` (list below).

## Migration: settings 2 → 3

For each character table: when `roadbookTrace` is a table, `trace = { current = {}, previous = roadbookTrace }`
(its strings unchanged, read by the tool as `legacy` entries); `roadbookTrace = nil`. A character without a trace
gets no `trace` field (created at the first entry). Test: `tests/test_migrations.lua`.

## Entry

One string (grammar in [contracts/trace-format.md](contracts/trace-format.md)): `t`, `kind`, then fields.
Validation: no tab inside a value; numbers written with at most one decimal for times and coordinates; no string
taken from a game event's arguments.

### Kinds

| Kind | Fields | Source |
|---|---|---|
| `session` | `date`, `level`, `version` | Trace start at `PLAYER_LOGIN` (also after `on`) |
| `reload` | `n` (entries kept) | load without rotation |
| `rotate` | `n` (entries moved to previous) | load with rotation |
| `dropped` | `n` | batch drop past the max |
| `on` / `off` | — | `/fqp trace on` / `off` |
| `stats` | `n`, `ms` (average per entry) | `PLAYER_LOGOUT` |
| `pos` | `m`, `c`, `x`, `y`, `zone`, `sub`, `why`; `rest` (true/false) on the `start` position; `inst` (instance type of `IsInInstance`: `none`, `party`, `raid`…) on the `start` position and at `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA` | ticker or event |
| `ev` | `e` (event name), `a1`…`an` (numbers or booleans); `inst` as for `pos` (the position unreadable, as inside an instance) | `K.TRACE_EVENTS` |
| `xp` | `d` (delta), `xp`, `max`, `lvl`, `npc` (creature target, if dead) | `PLAYER_XP_UPDATE` |
| `npc` | `e`, `npc` (creature id) | dialogue events (`GOSSIP_SHOW`, `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`, `MERCHANT_SHOW`, `TRAINER_SHOW`) |
| `obj` | `q`, `i`, `have`, `need` | objective progress (`LogQuests`) |
| `act` | `what`, then its fields (`step`, `key`, `value`, `cmd`; `list`: `q`, `add`; `listall`: `add`, `n`; `answer`: `popup`, `button` accept/alt/cancel, `reason` of a cancel not clicked) | `ns.Trace.Action`, `ns.Trace.Popup` |
| `rb` | `k` (Roadbook kind: focus, mark, freeze…), `step` (the step's key, for focus and mark), `i` (its index in the saved plan, as `plan` numbers it: travel, bind, fm… steps have no key), `text` | `Geo.Trace` |
| `plan` | `i`, `key`, `kind`, `at` (a travel step: its departure), `work`, `text` (a step without key: its title) | `freeze`, and `Geo.SaveRoute` after steps were removed or inserted |

### Recorded events (`K.TRACE_EVENTS`)

`PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED`, `PLAYER_DEAD`,
`PLAYER_ALIVE`, `PLAYER_UNGHOST`, `QUEST_ACCEPTED`, `QUEST_TURNED_IN`, `QUEST_REMOVED`, `QUEST_DETAIL`,
`QUEST_PROGRESS`, `QUEST_COMPLETE`, `GOSSIP_SHOW`, `QUEST_LOG_UPDATE` (objective progress only), `TAXIMAP_OPENED`,
`PLAYER_CONTROL_LOST`, `PLAYER_CONTROL_GAINED`, `ZONE_CHANGED`, `ZONE_CHANGED_NEW_AREA`, `PLAYER_ENTERING_WORLD`,
`UNIT_SPELLCAST_SUCCEEDED` (player, out of combat), `MERCHANT_SHOW`, `TRAINER_SHOW`, `MAIL_SHOW`,
`BANKFRAME_OPENED`, `PLAYER_UPDATE_RESTING`, `GROUP_ROSTER_UPDATE` (member count only, as `ev` field `n`), `HEARTHSTONE_BOUND`,
`UI_ERROR_MESSAGE` (error id only, out of combat).

## States of the current trace

```text
off --(/fqp trace on)--> recording --(#current >= 80 %)--> warned (popup once)
warned --(#current > max)--> drop 10 %, mark, popup again --> warned
any --(reload / logout, then load)--> load: #current >= 80 % ? rotate : reload mark --> recording (if on)
any --(/fqp trace off)--> off (entries kept)        any --(/fqp trace clear)--> both slots emptied
```
