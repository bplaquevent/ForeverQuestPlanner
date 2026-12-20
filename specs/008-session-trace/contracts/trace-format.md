# Contract: trace entries and the trace tool

The contract between the addon, which writes the entries, and `tools/trace.lua`, which reads them.

## Entry line

```text
entry  = time TAB kind *( TAB field )
time   = seconds since the last `session` mark, one decimal ("12.3")
kind   = 1*( %x61-7A )                      ; lowercase letters
field  = key "=" value                      ; key: letters and digits; value: any text without TAB
```

- Values are numbers, `true` / `false`, or short texts of the addon itself (zone names from the game's map,
  Roadbook texts, setting keys, command words). No value comes from a string argument of a game event.
- The kinds and their fields are those of [data-model.md](../data-model.md); a reader ignores unknown fields and
  shows unknown kinds as they are (forward compatible).
- A `session` mark restarts the time; the tool orders sessions by their position in `previous` then `current`.

## Legacy line

A line with no TAB is a line of the former trace (`dd/mm HH:MM:SS kind text`); the tool shows it as kind
`legacy`, in its place.

## Tool

```text
lua5.1 tools/trace.lua <SavedVariables file> --char <Name-Realm> [--out <file>]
```

- Loads the file with no global reachable; reads `ForeverQuestPlannerSettings.chars[<char>].trace` (and a former
  `roadbookTrace` if the data were not migrated yet).
- Writes Markdown to `--out` or to standard output; exit status 1 with a message when the file or the character
  has no trace.
- Report sections, in order: header (sessions with date and duration, entries per kind, `stats`, names replaced),
  summaries (steps planned vs actual; time on the spot; distance walked per step vs straight line; position jumps
  with no flight or teleport; recomputes and adaptive checks with their gains; deaths; XP per hour by source;
  gaps over 60 s), timeline (every entry, one line each, with its session time and its line number in the slot).
- The character's and realm's names are replaced by `Testchar-Testrealm` wherever they occur.

## Summaries

- **Steps planned vs actual**: an `rb focus` or `rb mark` names its step by `step` (its key), else by `i` (its
  index in the current plan: the `plan` entries since the last `i=1`); a keyless step is shown `kind #i`, followed
  by its `plan` entry's `text` when it has one. A
  travel step has no row: its `at` is its departure, so the travel time is in the `at` of the step it leads to;
  the first travel step focused starts that step's leg. A step starts at the start of its leg, else at its `rb
  focus`, else at the previous step's `rb mark`, and ends at its `rb mark`; a step focused again after another
  step was (a recompute put it later) starts again there, with the `plan` entry of that focus; actual = end −
  start; planned = its `plan` `at` minus the previous `plan` entry's `at`. Listed when actual > planned × 1.5 +
  60 s, or when the step never ended ("not done"; "replaced" for a keyless step of a plan replaced by a new one).
- **Time on the spot**: for each step, the time between the first `pos` within 50 yd of the step's last `pos`
  and the step's end.
- **Distance walked vs straight line**: the sum of the distances between consecutive `pos` of a step (same `c`)
  against the distance between its first and last `pos`; listed when the ratio is over 1.5 and the walk over
  200 yd.
- **Positions in an instance**: from an `inst` other than `none` to the next `inst=none`, the `pos` entries are
  left out of every summary (their coordinates are stale: the game gives no position inside an instance).
- **Jumps**: two consecutive `pos` more than 300 yd apart in under 10 s, neither of them with a `why` of control
  lost or gained, spellcast or entering world, the second one not within 10 s after an entering world (the game
  may give a position before the map is set).
- **Recomputes and gains**: every `rb replan` / `rb adapt` with its text, and the pairs of `rb adapt` less than
  30 s apart.
- **Deaths**: each `PLAYER_DEAD` with the step in progress and the last `pos` ("in instance" inside one).
- **XP by source**: the sum of the `xp` `d` with an `npc`, or recorded between a `PLAYER_REGEN_DISABLED` and
  3 s after the next `PLAYER_REGEN_ENABLED` (kills: in a group the creature is rarely the player's target), the `a2` of `QUEST_TURNED_IN` (quests), and
  the rest, per hour of session.
- **Gaps**: two consecutive entries more than 60 s apart while the player is not resting (the `rest` of the
  `start` position, then the last `PLAYER_UPDATE_RESTING`) nor in an instance (the last `inst`).
