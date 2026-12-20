# Research: Session trace for analysis

## Findings

- **Today's trace**: `Geo.Trace(kind, text)` (`Route.lua:16`) appends `date .. kind .. text` to
  `Settings().roadbookTrace`, the last `K.TRACE_MAX` = 300 lines, one `table.remove(t, 1)` per line past it; off
  unless `Settings().traceOn`. 14 callers (Custom, Roadbook, RoadbookStore, Route): focus, mark, freeze, clear,
  replan, recall, adapt, auto, list, keepdone, service. Commands `/fqp trace [on|off|clear]`
  (`Events.lua:355-370`).
- **Events and tickers**: one frame in `Events.lua` (`On(events, handler)`, events registered with `pcall` when
  they may be absent); tickers started at `PLAYER_LOGIN` (`K.PASS_TICK`, `K.ADAPT_TICK`). `PlayerPos()`
  (`Geo.lua:372`) gives `{ c, x, y }` in world yards from `C_Map`.
- **Windows**: `StaticPopupDialogs` (`FQP_RESET`, `FQP_FORMER_DATA`, `Events.lua`) with `ReloadUI()` in
  `OnAccept`: the project's modal window with buttons.
- **Saved data**: `Settings()` is the character's table; the `settings` set is at `dataVersion` 2
  (`Migrations.lua`), each step tested in `tests/test_migrations.lua`.
- **Quest log**: `LogQuests()` (`QuestLog.lua:112`) holds each quest's objectives with `have` and the need.
- **Tool precedent**: `tools/bench.lua` loads the SavedVariables file with `loadfile` and `setfenv(f, {})`,
  selects a character with `--char`; anonymised cases use `Testchar-Testrealm`; busted specs of tools in
  `tests/tools/`; project skills in `.claude/skills/<name>/SKILL.md`.
- **Click points**: Objective button (`ObjectiveButton.lua:403`), service shortcuts (`:512`), steps panel rows
  and buttons (`RoadbookPanel.lua:318`, `:384-469`), map pins (`RoadbookMap.lua`), settings (`Geo.SetParam`,
  `UI/Settings.lua:40`), commands (`SlashCmdList.FOREVERQUESTPLANNER`, `Events.lua:310`).
- **Saved data and disk**: the game writes saved variables only at a reload or a logout (platform behaviour); a
  crash loses what was not written.
- **Volume estimate** (SC-001): positions ≤ 720 per hour (one per 5 s while moving); XP, combats, quests,
  dialogues, zones ~300–600; out-of-combat spells and errors ~100: about 1500 per hour, under half of 5000.

## Decisions

### D1: where the trace lives

- **Decision**: `Trace.lua` (store: add, marks, bound, rotation, popup) after `SavedData.lua`; `TraceEvents.lua`
  (sources: event frame, position ticker, enrichers, objective progress) just before `Events.lua`, whose frame
  the test harness drives (`log.fire` goes to the last frame made); `Geo.Trace` kept and
  forwarding to the store; `ns.Trace.Action` for the addon's actions.
- **Rationale**: SOLID (store and sources change for different reasons), DRY (one store, the 14 callers
  unchanged), project practice (one file per concern).
- **Alternatives considered**: everything in `Route.lua` / `Events.lua` (two large files mix concerns); sources
  on the addon's event frame (trace changes would touch the addon's handlers).

### D2: form of an entry

- **Decision**: one string per entry, fields separated by tabs: time (seconds since the session mark, 0.1 s),
  kind, then `key=value` pairs; tabs inside a value replaced by spaces.
- **Rationale**: about a third of the saved size of a table per entry (keys repeated in the file), one
  `table.concat` per entry (SC-002), easy to split in the tool.
- **Alternatives considered**: a table per entry (size); columns (drop and rotation complex).

### D3: bound, drop and rotation

- **Decision**: `K.TRACE_MAX` = 5000; past it the oldest `K.TRACE_DROP` = 10 % dropped at once with one
  `dropped` mark; popup `FQP_TRACE_FULL` (reload / close) once per crossing of `K.TRACE_WARN` = 80 % and again
  at a drop; at `PLAYER_LOGIN`, a current trace past 80 % becomes the previous one, else a `reload` mark.
- **Rationale**: a shift per entry at 5000 entries costs 5000 moves; a batch drop costs it once per 500 entries.
  Size-triggered rotation keeps short reloads in one session (logrotate's `size` rule).
- **Alternatives considered**: stop recording when full (loses the end of a session); rotation at every load
  (an ordinary reload would push a short session out).

### D4: what is recorded

- **Decision**: positions every 5 s and 20 yd while moving, and at once on zone changes, flights (control lost
  or gained), spells cast, deaths, resurrections, entering the world; the events of `K.TRACE_EVENTS` (list in
  [data-model.md](data-model.md)) with only their number and boolean arguments; enrichers for the XP delta and
  level, the NPC id of a creature target or dialogue NPC (from its GUID, never a player), objective progress
  compared on `LogQuests()`; addon actions through `ns.Trace.Action`; a `plan` entry per step at `freeze`.
- **Rationale**: privacy by construction (OWASP Logging Cheat Sheet: event strings can hold other people's
  names or chat); spells and errors only out of combat to keep the volume low; the planned times let the tool
  compare planned and actual.
- **Alternatives considered**: keeping event strings and filtering names (a filter can miss); the combat log
  (out of scope, far too dense).

### D5: saved structure and migration

- **Decision**: `Settings().trace = { current = {}, previous = {} }`; settings step 2 → 3 moves `roadbookTrace`
  into `trace.previous` and removes it; `traceOn` unchanged.
- **Rationale**: constitution (Saved Data Migrations: a numbered step with its test, nothing erased).
- **Alternatives considered**: keeping `roadbookTrace` beside the new slots (two places for one thing).

### D6: tool and skill

- **Decision**: `tools/trace.lua <SavedVariables> --char Name [--out file]`, loading the file like
  `tools/bench.lua` (empty environment), writing a Markdown report (header, summaries, timeline) with the
  character and realm replaced by `Testchar-Testrealm`; the skill `.claude/skills/fqp-trace/SKILL.md` gives the
  procedure and what to look for, every finding citing its entries.
- **Rationale**: the analysis is the assistant's (spec); the tool prepares it. Deserialization Cheat Sheet: the
  saved file is data, loaded with no global reachable.
- **Alternatives considered**: the raw file only (heavy to read, not anonymised); a fully deterministic analyser
  (not what the maintainer asked).
