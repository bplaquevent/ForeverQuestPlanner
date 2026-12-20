# Tasks: Session trace for analysis

**Input**: Design documents from `/specs/008-session-trace/` (spec.md, plan.md, research.md, data-model.md,
contracts/trace-format.md, quickstart.md)

**Tests**: required by the constitution (a change of the game logic comes with its test), written first.

**Format**: `- [ ] T### [P?] [Story?] Description with file path`

## Phase 1: Setup

- [X] T001 `ForeverQuestPlanner.toc`: `Trace.lua` after `SavedData.lua`; `TraceEvents.lua` after `Debug.lua`,
  just before `Events.lua` (the harness drives the last frame made, Events.lua's). Both files created with the
  header comment, `local _, ns = ...`, imports, and `-- Shared with the next files.` exporting `ns.Trace` /
  `ns.TraceEvents` (empty tables for now). `tools/check.sh` green (imports, luacheck).

---

## Phase 2: Foundational (the store; blocks every story)

**Goal**: one store for every entry, the former trace migrated, the commands kept.

### Tests (write first, they MUST fail before T004–T006)

- [X] T002 `tests/test_migrations.lua`, shipped step settings 2 → 3 (data-model.md "Migration: settings 2 → 3"):
  a character with `roadbookTrace = { "01/12 10:00:00 focus x" }` and `traceOn = true` → `trace.previous` holds
  that line, `trace.current` empty, `roadbookTrace` nil, `traceOn` kept; a character without `roadbookTrace` gets
  no `trace`; `Migrations.Current("settings") == 3`.
- [X] T003 New `tests/test_trace.lua` (harness login; `env.GetTime` and `env.date` faked): with the trace off,
  `ns.Trace.Add("rb", { k = "focus", text = "a" })` records nothing; `/fqp trace on` (through
  `env.SlashCmdList.FOREVERQUESTPLANNER("trace on")`) records an `on` mark; `Geo.Trace("focus", "step 1")` gives
  one entry of kind `rb` with `k=focus` and `text=step 1` (contracts/trace-format.md grammar: time with one
  decimal, TAB separators, a TAB inside a text replaced by a space); `/fqp trace clear` empties `current` and
  `previous`; `/fqp trace off` stops recording (an `off` mark, then nothing).

### Implementation

- [X] T004 `Migrations.lua`: settings step 2 → 3 (data-model.md "Migration"), comment citing spec 008 FR-011.
  T002 green.
- [X] T005 `Trace.lua`: `Trace.Slots()` (creates `Settings().trace = { current = {}, previous = {} }` on demand),
  `Trace.On()`, `Trace.Add(kind, fields, order)` (fields written in `order` when given, else sorted keys; values
  `tostring`, numbers through `string.format("%.1f")` when not integers, TABs replaced), `Trace.Mark(kind,
  fields)` (adds even at the first entry of a session), `Trace.Session()` (the `session` mark: `date`, `level`,
  `version` from `GetAddOnMetadata`, and the time origin `GetTime()`), `Trace.Clear()`. Time of an entry =
  `GetTime() - origin`. Constants `K.TRACE_MAX`, `K.TRACE_WARN`, `K.TRACE_DROP` (data-model.md "Saved
  structure"). `Route.lua` `Geo.Trace(kind, text)` becomes `ns.Trace.Add("rb", { k = kind, text = text },
  { "k", "text" })`; `K.TRACE_MAX = 300` removed there.
- [X] T006 `Events.lua` `/fqp trace` commands: `on` → `traceOn = true`, `Trace.Session()`, `on` mark, then
  `ns.TraceEvents.Start()`; `off` → `off` mark, `traceOn = nil`, `ns.TraceEvents.Stop()`; `clear` →
  `Trace.Clear()`; `trace` alone → state and the sizes of `current` / `previous` (new `L[...]` texts, translated
  in `Locales/frFR.lua`), then the last 20 entries of `current`. T003 green.

**Checkpoint**: `tools/test.sh` green; the Roadbook entries of today go through the store.

---

## Phase 3: User Story 1 - The trace follows the player's moves (Priority: P1) 🎯 MVP

**Goal**: positions while moving and at the listed events (FR-001, FR-002).

**Independent Test**: `tests/test_trace_events.lua`, positions part.

- [X] T007 [US1] New `tests/test_trace_events.lua` (harness login, trace on; `PlayerPos` faked through
  `ns.PlayerPos` replaced after `Geo.lua`'s load; `env.GetTime` driven by the test; `env.GetZoneText` /
  `GetSubZoneText` faked; the TraceEvents frame = `log.frames[#log.frames - 1]`): calling
  `ns.TraceEvents.Tick()` while the position moves 30 yd every 5 s records one `pos` per tick (fields `m`, `c`,
  `x`, `y`, `zone`, `sub`, `why=move`); moving 30 yd after 2 s records nothing; standing still for 60 s records
  nothing; `ZONE_CHANGED_NEW_AREA`, `PLAYER_CONTROL_LOST`, `PLAYER_CONTROL_GAINED`, `PLAYER_DEAD`, `PLAYER_ALIVE`,
  `PLAYER_UNGHOST`, `PLAYER_ENTERING_WORLD`, and `UNIT_SPELLCAST_SUCCEEDED` of the player out of combat
  (hearthstone, teleports) each record a `pos` at once with `why=<event>` (boats and zeppelins show as
  `ZONE_CHANGED*` positions); position unreadable
  (`PlayerPos` nil) → no `pos`; trace off → `Tick()` records nothing (scenarios 1–4). Fails before T008.
- [X] T008 [US1] `TraceEvents.lua`: `TraceEvents.Tick()` (data-model.md `pos`; `K.TRACE_POS_TICK`,
  `K.TRACE_POS_EVERY`, `K.TRACE_POS_YARDS`; distance with `ns.Dist`; `m` from
  `C_Map.GetBestMapForUnit("player")`, as `PlayerPos` reads it), `TraceEvents.Position(why)`,
  `TraceEvents.Start()` (ticker `C_Timer.NewTicker(K.TRACE_POS_TICK, …)` through `Guard`, the event frame
  registering the listed events with `pcall`), `TraceEvents.Stop()` (ticker cancelled, events unregistered);
  `Events.lua` `PLAYER_LOGIN`: `ns.TraceEvents.Start()` when `Settings().traceOn`. T007 green.

**Checkpoint**: User Story 1 works alone.

---

## Phase 4: User Story 2 - The trace records the game events (Priority: P1)

**Goal**: the events of `K.TRACE_EVENTS`, their numbers only, the enrichers, objective progress, the addon's
actions and the plan of the steps (FR-003 to FR-006, FR-014).

- [X] T009 [US2] `tests/test_trace_events.lua`, events part: each event of `K.TRACE_EVENTS` fired once on the
  TraceEvents frame gives one entry (`ev` with `e=<name>`, or its enriched kind: `xp`, `npc`, `obj`); string
  arguments never appear (fire `UI_ERROR_MESSAGE` with `(51, "Trop loin")`: the entry holds 51, not the text);
  an event outside the list gives nothing; `PLAYER_XP_UPDATE` with `UnitXP` 100 → 250 gives `xp` `d=150` and
  `npc=<id>` when the target is a dead creature (`UnitGUID("target")` = `"Creature-0-1-1-1-1234-0"`,
  `UnitIsDead`), no `npc` for a player target; `QUEST_TURNED_IN` (1, 450, 0) gives `ev` with `a1=1 a2=450 a3=0`;
  `GOSSIP_SHOW` with `UnitGUID("npc")` a creature gives `npc` `npc=<id>`; `UNIT_SPELLCAST_SUCCEEDED` in combat
  (`UnitAffectingCombat` true) gives nothing, out of combat gives `ev` with the spell id; `GROUP_ROSTER_UPDATE`
  gives `n=<GetNumGroupMembers()>`; objective progress: `LogQuests` faked with quest 7 objective 1 have 2 → 3 then
  `QUEST_LOG_UPDATE` → one `obj` `q=7 i=1 have=3 need=…` (scenarios 1, 2, 4). Fails before T010–T011.
- [X] T010 [US2] `TraceEvents.lua`: `K.TRACE_EVENTS` (data-model.md "Recorded events"), the generic handler
  run through `Guard` (a failure tells its message and never stops the addon's own handlers; numbers and
  booleans as `a1…an`), enrichers (XP delta, creature id from a GUID `Creature-…-<id>-…`, combat
  filter, group count), objective progress throttled to 1 s comparing `ns.LogQuests()` objectives to the last
  seen. T009 events part green.
- [X] T011 [US2] `TraceEvents.lua` positions on events (T008's list) wired in the same handler. T007 and T009
  green together.
- [X] T012 [US2] `tests/test_trace.lua`, actions: `ns.Trace.Action("objective", { step = "turnin:1" })` gives
  `act what=objective step=turnin:1`; `Geo.ClickStep(st)` (`RoadbookMap.lua`, used by the panel and the map pins)
  on a saved step gives `act what=step step=<its key>`; the Objective button's click handler (exported by T013 as
  `CP.ObjectiveClick` when it is not already reachable) gives `act what=objective`; a `/fqp npc` command gives
  `act what=cmd cmd=npc`; `Geo.SetParam` of a
  setting gives `act what=setting key=… value=…`; `Geo.Freeze` of a two-step route gives two `plan` entries
  (`i`, `key`, `kind`, `at`, `work`) (scenario 3, FR-004, FR-005). Fails before T013.
- [X] T013 [US2] `Trace.lua` `Trace.Action(what, fields)`; calls added: `ObjectiveButton.lua` click handler
  (`:403`, step key) and service shortcuts (`:512`, service key); `RoadbookPanel.lua` `RowClick` (step key, button)
  and the panel buttons (empty, recompute, auto, track, info, hide done); `RoadbookMap.lua` `Geo.MapPinClick`
  (step key); `UI/Settings.lua` `Geo.SetParam` (key, value); `Events.lua` slash command (first word, never the
  rest); `RoadbookStore.lua` `plan` entries after the `freeze` entry. T012 green.

**Checkpoint**: User Stories 1 and 2 work; `tools/test.sh` green.

---

## Phase 5: User Story 3 - Bounded trace, warning and rotation (Priority: P2)

- [X] T014 [US3] `tests/test_trace.lua`, bound: with `K.TRACE_MAX = 20` set by the test: entries up to 16 (80 %)
  show `FQP_TRACE_FULL` once (`log.popups`), not again at 17; the 21st entry drops the oldest 2 (10 %) in one
  go, adds one `dropped n=2` mark and shows the popup again; the popup's `OnAccept` calls `ReloadUI`
  (`log.reloads`); rotation at login (`ns.Trace.Load()` as `PLAYER_LOGIN` calls it): 17 entries → `previous` =
  them, `current` = a `rotate` mark then the `session` mark; 5 entries → kept, a `reload` mark appended; with
  the trace off, 17 entries rotate too and no `session` mark is added; `PLAYER_LOGOUT` fired → one `stats` mark
  with `n` = the entries added in the session and a number `ms` (scenarios 1–5, SC-002). Fails before T015.
- [X] T015 [US3] `Trace.lua`: threshold check in `Trace.Add` (a flag set when the popup shows, at the crossing
  and at each drop; cleared only by a rotation, a clear, or the count falling below the threshold), batch drop
  with its mark, `StaticPopupDialogs["FQP_TRACE_FULL"]` (text with the fill in %,
  `button1 = L["Reload"]` → `ReloadUI()`, `button2 = CLOSE or L["Close"]`, `timeout = 0`, `whileDead = true`,
  `hideOnEscape = true`), `Trace.Load()` (rotation rule, research D3, the same whether the trace is on or off;
  the `session` mark only when on) called from `Events.lua` `PLAYER_LOGIN`
  before `TraceEvents.Start()`; `PLAYER_LOGOUT`: `stats` mark (`n`, `ms` measured with `debugprofilestop` around
  `Trace.Add`). New texts in `Locales/frFR.lua`. T014 green.

---

## Phase 6: User Story 4 - Report and analysis procedure (Priority: P2)

- [X] T016 [P] [US4] `tests/tools/trace_sample.lua`: an anonymised saved data sample (`Testchar-Testrealm`)
  with a `previous` holding two legacy lines and a `current` holding a session: `session`, `plan` of 2 steps,
  `pos` entries, `rb focus`, `xp`, `rb mark`, a `reload` mark, another session; the realm also written once in a
  `rb` text. It also holds one case of each summary of contracts/trace-format.md "Summaries": a far step, a step
  never ended, a detour, a jump, two `rb adapt` 20 s apart, a death, kill and quest XP, a gap; and a second
  character `Other-Testrealm` with only a former `roadbookTrace`.
- [X] T017 [US4] New `tests/tools/trace_spec.lua` (busted): running `tools/trace.lua` on the sample with
  `--char Testchar-Testrealm` returns the report; it holds the header (2 sessions in `current`, legacy lines
  counted), one check per summary of the contract (the far step with both times, "not done", the detour ratio,
  the jump, the adaptive pair, the death with its step, XP split kills / quests / rest, the gap), the timeline in
  order with the reload marked, no `Testrealm` left (replaced, count shown); `--char Other-Testrealm` gives its
  lines as `legacy`; a generated trace of 5000 + 5000 entries is reported in under 10 s (`os.clock`); a missing
  character exits 1 with a message; the file is loaded with no global reachable (a sample calling `os.exit`
  does nothing) (scenarios 1–3, SC-004). Fails before T018.
- [X] T018 [US4] `tools/trace.lua` (contracts/trace-format.md "Tool"): argument parsing like `tools/bench.lua`,
  loading with `loadfile` + `setfenv(f, {})`, entries split on TAB (legacy lines kept), the summaries as
  contracts/trace-format.md "Summaries" defines them, and the timeline in Markdown, names replaced. T017 green.
- [X] T019 [P] [US4] `.claude/skills/fqp-trace/SKILL.md` (frontmatter `name`, `description` saying when to use
  it): the procedure (`/fqp trace on`, play, `/reload`; the SavedVariables path from `.env.local`; the tool to
  the scratchpad; summaries then timeline), what to look for (research D6 list), every finding with its entries
  (session time and line), findings proposed never applied, issues only on request (scenario 4).

---

## Phase 7: Polish

- [X] T020 `CLAUDE.md` file table: `Trace.lua`, `TraceEvents.lua`, `tools/trace.lua`, the skill; `README.md`:
  `/fqp trace` (positions, events, actions, rotation, window, the tool).
- [X] T021 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences (the solver is untouched).
- [X] T022 In game, `specs/008-session-trace/quickstart.md` steps 1 to 7 (maintainer); step 8 (SC-005) on the
  maintainer's request. Checked by the Kaiju-Gozu traces of 2026-12-19 and 2026-12-20: steps 1, 2, 4, 5, the window
  of step 6 (accepted at 4063 entries, then rotated), step 7 (0.032 ms per entry) and step 8 (analysis that led to
  spec 009). Postponed by the maintainer to after the release (2026-12-20): a setting changed, a click on the
  Objective button and on a step of the panel, `/fqp trace` (step 3), no adaptive check aboard a boat or a
  zeppelin, the class flight from Moonglade taken alone.
- [X] T023 Commits on the maintainer's request: `docs(spec): …` (spec, plan, research, data-model, contract,
  quickstart, tasks, checklist), `feat(trace): …` (store, migration, sources, window), `feat(tools): …` (tool,
  sample, spec, skill), `docs: …` (CLAUDE.md, README), `fix(roadbook): know a learned flight point shared by both
  factions' nodes` (T029), `fix(roadbook): keep the Objective button working while the position is unknown`
  (T031, with the spec 002 amendment); last `chore(release): 0.4.0`; merge `--no-ff`, tag
  `v0.4.0`, push on request.

---

## Phase 8: In-game feedback (first trace, 2026-12-11)

The first trace (two sessions in a capital) showed false gaps while resting, list changes without their click,
and travel, bind, fm and hearth steps left out of the step summary (they have no key).

- [X] T024 [US1] `TraceEvents.Start` writes `rest` on the `start` position (`IsResting`): the event only tells a
  change. Test `tests/test_trace_events.lua` (false, then true after `trace on` while resting).
- [X] T025 [US2] `Geo.Trace` (`Route.lua`) adds `i`, the step's index in the saved plan; `Geo.RouteRemove` /
  `RouteInsert` flag the plan, `Geo.SaveRoute` then writes its `plan` entries again (`TracePlan`, shared with
  `Geo.Freeze`, `RoadbookStore.lua`). Tests `tests/test_trace.lua`.
- [X] T026 [US2] `Trace.Popup(name, def)` (`Trace.lua`) records the answers (accept, alt, cancel with its reason)
  of every addon popup, wrapped where defined; `Geo.CustomToggle` and the category buttons
  (`Geo.CustomBulkButtons`, `UI/Tracking.lua`) record `act list` / `listall`. FR-004 amended. Tests
  `tests/test_trace.lua`.
- [X] T027 [US4] `tools/trace.lua`: steps named by key, else by index (`kind #i`); a travel step starts the leg of
  the step it leads to; keyless steps of a replaced plan "replaced"; `rest` of the start position read. Sample
  character `Walker-Fakerealm`, two checks in `tests/tools/trace_spec.lua`; contract and data-model updated.
- [X] T028 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.
- [X] T029 Found by the second trace (Booty Bay's flight master to activate although learned): two flight nodes
  share a name (a goblin town's flight master of each faction); `Geo.TaxiNames` (`Geo.lua`) gives the name to
  the node the character can use, so `Geo.KnownNodes` and `CP.NearDest` read the right one. It belongs to the
  flight knowledge (specs 006/007), fixed here at the maintainer's request. Test
  `tests/test_flight_node_names.lua` (both factions, both orders of the game's list).
- [X] T030 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.
- [X] T031 Found by the third trace (in a dungeon, every click on the Objective button computed again and failed
  for want of a position; the right click never showed the steps panel): `CP.ObjectiveClickUnsafe`
  (`ObjectiveButton.lua`) skips the pending computation while the position is unknown and a former Roadbook
  exists; the click acts on that Roadbook, and the computation runs by itself once the position is back
  (`CP.Resume`). It belongs to specs/002-roadbook-pending-compute (FR-004 and User Story 2 scenario 5 amended),
  fixed here at the maintainer's request. Test `tests/test_roadbook_follow.lua` case 14c (former Roadbook,
  position unknown or known).
- [X] T032 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.
- [X] T033 Tests first, from the third trace's limits: `tests/test_trace_events.lua` (`inst` on the start
  position, at `PLAYER_ENTERING_WORLD` as position or event, at `ZONE_CHANGED_NEW_AREA`, none at `ZONE_CHANGED`),
  `tests/test_trace.lua` (a keyless step's title as `text` of its `plan` entry), `tests/tools/trace_sample.lua`
  character `Delver-Fakerealm` and three checks in `tests/tools/trace_spec.lua` (fight XP as kills, no gap and
  deaths "in instance", keyless step named).
- [X] T034 `TraceEvents.lua`: `inst` (`IsInInstance`'s type) on the start position, `PLAYER_ENTERING_WORLD` and
  `ZONE_CHANGED_NEW_AREA`; `RoadbookStore.lua` `TracePlan`: `text` for a step without key.
- [X] T035 `tools/trace.lua`: XP in a fight or up to `T.KILL_GRACE` s after it counted as kills; in an instance no
  gap, positions left out, deaths "in instance"; keyless steps named by their `text`. The skill tells that no
  position inside an instance is expected.
- [X] T036 spec.md FR-002 (instance type recorded), data-model.md (`inst`, `plan` `text`), contract summaries.
- [X] T037 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.
- [X] T038 Found in game during T022 (`Route.lua:239: attempt to compare local 'start' (a secret number value…)`,
  from `CP.AdaptStamp` at the end of an adaptive check a fight had started meanwhile): the game hides cooldowns
  from addons in some situations (secret values). `Geo.SpellReady` and `Geo.HearthReady` (`Route.lua`) share a
  local `CooldownLeft` that never compares a hidden value (`issecretvalue`): it gives the time left by the end
  last read. It belongs to the ways back (specs 003/005), fixed here at the maintainer's request. Test
  `tests/test_secret_cooldowns.lua`.
- [X] T039 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.
- [X] T040 Found by the trace of T022 (all 6 automatic recomputes of a 2 h session needless, 14 min without
  adaptive check), belonging to specs 005/003, fixed here at the maintainer's request. Tests first, new
  `tests/test_recall_changes.lua`: `Geo.RecallChanged` (a cooldown ended at its saved end is no change; a reset
  before it, a use, a moved end are); a planned teleport (`CP.RecallCast`) judged by nothing before its arrival,
  then the state read saved (`CP.RecallArrived`, `CP.RecallCheck`); an unplanned one adapts the route.
- [X] T041 Test first, `tests/adaptive/state_spec.lua`: the facts read again after a `mismatch` of `Plan.Improve`
  (the game's quest log behind a step just done), then kept again.
- [X] T042 `Roadbook.lua`: `CP.RecallCast` (planned: `CP.recallPlanned = "cast"` instead of a restamp 1.5 s
  after the cast, inside the loading screen), new `CP.RecallArrived` (called by `Events.lua` with
  `FQP_HEARTH_ARRIVED`), `CP.RecallCheck` (nothing judged while `"cast"`, the state saved once `"arrived"`),
  `CP.AdaptCheck` (a `mismatch` keeps no facts); `Route.lua`: `Geo.RecallChanged` (a cooldown ended at its saved
  end, within `K.RECALL_TOLERANCE`, is no change).
- [X] T043 `specs/005-adaptive-following/spec.md` FR-004 (a mismatch keeps no facts) and FR-008 (a cooldown
  ended at its saved end and a planned teleport are not changes of the ways back).
- [X] T044 `tools/test.sh` green; `tools/bench_compare.sh` 0 differences.

---

## Dependencies & Execution Order

- T001 → Phase 2 (T002–T006) → User Stories. US1 (T007–T008) before US2 (T009–T013: same test file, and T011
  wires US1's positions into US2's handler). US3 (T014–T015) needs only Phase 2. US4 (T016–T019) needs only the
  entry format (contract): T016 and T019 can be written at any time [P].
- Polish after the stories; T022 needs the maintainer; T023 last.
- MVP: Phase 2 + US1 + US2 (a richer trace); US3 makes it safe for long sessions; US4 makes it usable.

## Implementation notes

- T014: the bound is tested with `K.TRACE_MAX = 50` (warning at 40, 5 dropped at once): with 20, a drop of 2
  plus its mark leaves the trace full again, so every next entry would drop; the rotation cases keep 20.
- T010: the objective counts are read live by `GetObjectives` (`QuestLog.lua`) for the quests of `LogQuests`,
  whose capture may lag behind `QUEST_LOG_UPDATE`; they are also compared at each tick of the position.
- T013 / contract: `Geo.Trace(kind, text, st)` takes the step concerned; `rb` entries of `focus` and `mark` carry
  its key (`step`), which the report's step summary needs (data-model.md and the contract updated).
- `tests/adaptive/removal_spec.lua` (spec 005 FR-010) pinned the settings version at 2: now 3, with a comment.
