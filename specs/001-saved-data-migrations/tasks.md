---
description: "Tasks of feature 001: saved data migrations"
---

# Tasks: Saved Data Migrations

**Input**: Design documents from `specs/001-saved-data-migrations/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/saved-data.md, quickstart.md

**Tests**: required (FR-013, constitution "Tests"). Each test task comes before the code it checks and
fails until that code exists. Tests run with `tools/test.sh`.

**Organization**: by user story; Setup and Foundational first.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1–US4 of spec.md
- Paths are relative to the repository root (single project, load order = `ForeverQuestPlanner.toc`)

## Conventions for every task

- Code rules of the constitution: `local _, ns = ...` first, imports `local A = ns.A`, exports after
  `-- Shared with the next files.`, no wrapped import/export line, 120 characters per line, no luacheck
  directive, user strings through `L[...]` with their French in `Locales/frFR.lua` (keys roughly
  alphabetical).
- Test data steps: `tests/test_migrations.lua` puts test steps into `ns.Migrations.sets[name].steps`
  through the harness hook `after["Migrations.lua"]` (replacing a name of `ns` between two files), never
  by changing the code's text. The standard test steps used below, called **TS**, are:
  - settings: step A `function(d) d.moved = d.old; d.old = nil end`, step B
    `function(d) d.count = (d.count or 0) + 1 end` (current version 3);
  - questLogs: step C `function(d) d.mark = true end` (current version 2);
  - a failing variant **TS-fail** where settings step B is `function() error("boom") end`.
- `same(a, b)`: a deep-equality helper written in `tests/test_migrations.lua`.

---

## Phase 1: Setup

**Purpose**: declare the new file and saved variable

- [X] T001 In `ForeverQuestPlanner.toc`: add the line `Migrations.lua` just before `SavedData.lua`; append
  `, ForeverQuestPlannerBackup` to `## SavedVariables`; bump `## Version` from `2.58.135` to `2.58.136`
- [X] T002 [P] In `.luacheckrc`: add `"ForeverQuestPlannerBackup"` to `globals` (after
  `"ForeverQuestPlannerBench"`)
- [X] T003 [P] In `tests/harness.lua`: `H.login` fires `log.fire("ADDON_LOADED", "ForeverQuestPlanner")`
  before `log.fire("PLAYER_LOGIN")`; update the comment of `H.login`. In
  `tests/test_roadbook_follow.lua` case 13 (line ~460), fire `ADDON_LOADED` with `"ForeverQuestPlanner"`
  before `PLAYER_LOGIN`

---

## Phase 2: Foundational (engine)

**Purpose**: the pure engine of contracts/saved-data.md, used by every story

- [X] T004 Write the engine section of `tests/test_migrations.lua` (loads `Migrations.lua` alone with
  `loadfile("Migrations.lua")("ForeverQuestPlanner", ns)`, then sets TS): `Current` (settings 3,
  questLogs 2, capture 2 with no step); `Version` (absent → `first`; 2 → 2; `0`, `-1`, `1.5`, `"2"` →
  nil, data-model.md "Sets of saved data", version rule); `Run` on current data returns the same table,
  unchanged; `Run` from version 1 returns a copy with `moved`, `count == 1`, `dataVersion == 3`, input
  deep-equal to before and still at version 1; from version 2 only step B applied; absent version taken as
  1; newer (4) → `nil, "newer", 4, 3`; invalid → `nil, "failed", <message>`; TS-fail from 1 →
  `nil, "failed", msg` with `msg` holding `settings`, `2` and `boom`, input unchanged; `Copy` gives equal
  values in distinct nested tables; capture set uses field `version`, first 2 (data-model.md
  "Sets of saved data": capture row); `Version("capture", { version = 1 })` → 2
- [X] T005 Create `Migrations.lua` (header comment: what it is, pure Lua, loaded by the game and
  `tools/bench.lua`) per contracts/saved-data.md "`ns.Migrations`": table `M.sets` with `settings`
  `{ field = "dataVersion", first = 1, steps = {} }`, `questLogs` `{ field = "dataVersion", first = 1,
  steps = {} }`, `capture` `{ field = "version", first = 2, steps = {} }` (data-model.md "Sets of saved
  data"); `M.Current`, `M.Version` (positive integer check: `type(v) == "number" and v >= 1 and v ==
  math.floor(v)`; absent or below `first` → `first`, data-model.md "Sets of saved data" version rule),
  `M.Copy` (recursive, keys and values), `M.Run` (copy once, apply `steps[v - first + 1]`
  for each v from the data's version to current − 1, each through `xpcall` with a closure and the handler
  `debug and debug.traceback or tostring`, error message `"<set> <v> -> <v+1>: <error>"`; set the field to
  current on the copy; data-model.md "Migration step": a step never writes the field); export
  `ns.Migrations = M`. T004 passes

**Checkpoint**: engine green; no behaviour of the addon changed yet

---

## Phase 3: User Story 1 - Data kept across an update (P1) 🎯 MVP

**Goal**: live sets migrated at `ADDON_LOADED`, atomically, silently

**Independent Test**: login with settings at version 1 and TS: every value found in its new place, no
message (quickstart.md, rows US1)

### Tests for User Story 1

- [X] T006 [US1] Login section of `tests/test_migrations.lua` (with `H.login` and TS): settings at
  version 1 → `moved`, `count == 1`, `dataVersion == 3`, `chars` kept, no chat line beyond those of a
  plain `login({})`; at version 2 → only step B; at version 3 → `env.ForeverQuestPlannerSettings` is the
  very table given, unchanged; without `dataVersion` → as version 1; questLogs without version →
  `mark == true`, `dataVersion == 2`, character records kept; both sets behind → both migrated; a
  second character's record in `chars` migrated too; first install `{}` → after
  `ns.Settings()` the root has `dataVersion == 3`; after `ns.Snapshot()`
  `ForeverQuestPlannerDB.dataVersion == 2` (data-model.md "Sets of saved data": stamped at creation);
  before `ADDON_LOADED` (`H.session` then `log.fire("SPELLS_CHANGED")`) a spy put in
  `ns.Geo.ForgetTeleportDests` is not called, and is called after `ADDON_LOADED` and `PLAYER_LOGIN`
- [X] T007 [P] [US1] In `tests/test_saved_data.lua`: remove the "stored numbers" loop and the
  "captures alone" case (erase on version bump, gone); `stamped(env)` becomes
  `env.ForeverQuestPlannerSettings.dataVersion == ns.Migrations.Current("settings")` (no
  `learnedVersion`); replace `saidCharacters` / `saidLearned` checks by "no more chat lines than a plain
  `login({})`"; keep the reset, damaged pass, per-character and real-file cases

### Implementation for User Story 1

- [X] T008 [US1] In `SavedData.lua`: remove `DATA_VERSION`, `LEARNED_VERSION`, `CheckDataVersion` and its
  export; import `local Migrations = ns.Migrations`; `SettingsRoot` creates
  `{ dataVersion = Migrations.Current("settings") }` (data-model.md `Sets of saved data.dataVersion`, settings and
  questLogs rows); add `QuestLogsRoot()` (creates
  `ForeverQuestPlannerDB = { dataVersion = Migrations.Current("questLogs") }` when it is not a table,
  returns it); add `PrepareSaved()` per contracts/saved-data.md and data-model.md "Login states", ok path
  only in this task: a local list `LIVE` of `{ name, get = function() return <global> end, set =
  function(v) <global> = v end }` for `settings` / `ForeverQuestPlannerSettings` and `questLogs` /
  `ForeverQuestPlannerDB` (explicit accessors, no `_G`); a nil global is skipped, a non-table one is
  "failed"; run every set with `Migrations.Run`, then commit all results (set the global, write the field
  to current) only when none is newer or failed; return `{ state = "ok" }`; export `PrepareSaved` and
  `QuestLogsRoot`. Update the file's header comment
- [X] T009 [US1] In `QuestLog.lua`: import `QuestLogsRoot`; in `Snapshot` replace
  `ForeverQuestPlannerDB = ForeverQuestPlannerDB or {}` and the assignment by
  `QuestLogsRoot()[CharKey()] = { ... }`
- [X] T010 [US1] In `Events.lua`: first line `local addonName, ns = ...`; import `PrepareSaved` instead of
  `CheckDataVersion`; register `ADDON_LOADED`; handler: when the name is `addonName`, unregister
  `ADDON_LOADED`, `local ok, saved = Guard(PrepareSaved)`, `f.saved = ok and saved or { state = "failed", error =
  "PrepareSaved" }` (the Guard already told the error), `f.ready = f.saved.state == "ok"`; in the `OnEvent` script,
  dispatch nothing but `ADDON_LOADED` and `PLAYER_LOGIN` while `f.ready` is not true; in `PLAYER_LOGIN`,
  remove the `CheckDataVersion` block and its two messages
- [X] T011 [P] [US1] In `Locales/frFR.lua`: remove the two keys "This version cannot use the characters'
  saved data…" and "This version cannot use what the addon learned in game…"

**Checkpoint**: T006, T007 green; `tools/test.sh` OK

---

## Phase 4: User Story 2 - Failed migration, nothing lost (P2)

**Goal**: failure leaves the data untouched, keeps a copy, disables the addon with the ways out, reset
still works; a fixed version resolves the copy

**Independent Test**: TS-fail login, then reset, then a fixed login (quickstart.md, rows US2 and edge case)

### Tests for User Story 2

- [X] T012 [US2] Failure section of `tests/test_migrations.lua` (TS-fail; settings at version 1, a
  questLogs table, a bench table): globals are the same tables and deep-equal to copies made before login;
  `ForeverQuestPlannerBackup.settings` and `.questLogs` deep-equal the originals, `.made` a string,
  `.erased` nil, no bench in it (data-model.md "Kept copy"); exactly one chat line holds `boom`, and in it
  the markers "version précédente", "version corrigée", "/fqp reset :", "/fqp reset all" appear in this
  order; `/fqp hearth` prints the short line and leaves `noHearth` nil; a spy in
  `ns.Geo.ForgetTeleportDests` is not called by `SPELLS_CHANGED`; a second login with a backup
  `{ settings = { marker = 1 } }` already there keeps that backup (edge case)
- [X] T013 [US2] Reset-while-disabled section of `tests/test_migrations.lua` (TS-fail): `/fqp reset` shows
  `FQP_RESET`; its `OnAccept` erases `chars`, keeps `learned`, leaves `dataVersion == 1`, keeps the backup
  with `erased == true`, reloads once; `/fqp reset all` + `OnAccept`: `learned` erased,
  `dataVersion == Migrations.Current("settings")`, backup kept with `erased == true` (research.md R8;
  data-model.md "Kept copy.erased")
- [X] T014 [US2] Fixed-version section of `tests/test_migrations.lua` (TS, no failure): backup not erased →
  data migrated, `ForeverQuestPlannerBackup == nil`, no popup; backup erased → popup `FQP_FORMER_DATA`
  shown; its `OnAccept` puts the migrated backup sets in the globals (stamped current), backup nil,
  one reload; its `OnCancel` keeps the current data, backup nil, no reload; a login without answering
  asks again; backup erased whose settings fail (TS-fail on the backup's version 1 while the live data is
  at version 3) → no popup, backup kept, one chat line with `boom`, `/fqp hearth` works (US2-6)

### Implementation for User Story 2

- [X] T015 [US2] In `SavedData.lua` `PrepareSaved`: on failure, when `ForeverQuestPlannerBackup` is nil,
  set it to `{ settings = Migrations.Copy(<settings>), questLogs = Migrations.Copy(<questLogs>), made =
  date("%Y-%m-%d %H:%M:%S") }` (nil sets stay nil; data-model.md `Kept copy.settings`, `Kept copy.questLogs`,
  `Kept copy.made`), return
  `{ state = "failed", error = msg }`; after a successful commit: backup without `erased` → set to nil;
  backup with `erased` → run each of its sets through `Migrations.Run`; all ok → keep the results in a
  file local `former`, return `{ state = "ok", askFormer = true }`; one fails → return
  `{ state = "ok", formerError = msg }` and keep the backup. Add `RestoreFormer()` (sets the globals to
  `former`'s sets, stamped, nil included: the copy replaces the current data;
  `ForeverQuestPlannerBackup = nil`) and `DropFormer()`
  (`ForeverQuestPlannerBackup = nil`); export both
- [X] T016 [US2] In `SavedData.lua` `EraseData`: new root `{}` with what is kept; `root.dataVersion =
  old.dataVersion` when `chars` or `learned` is kept, `Migrations.Current("settings")` otherwise
  (research.md R8); when `ForeverQuestPlannerBackup` is a table, set its `erased = true`
  (data-model.md `Kept copy.erased`)
- [X] T017 [US2] In `Events.lua` `PLAYER_LOGIN`, before `InitDeps`: state `failed` → `f.disabled =
  L[<short failed line>]`, `f.resetAllowed = true`, `f:UnregisterAllEvents()`, print in red
  `L[<failure message>]:format(error)` once, return. State ok with `formerError` → print
  `L[<former still failing>]:format(formerError)` once, continue. State ok with `askFormer` → at the end of
  the login, `StaticPopup_Show("FQP_FORMER_DATA")`. Define `StaticPopupDialogs["FQP_FORMER_DATA"]`
  (`button1 = L["Get it back"]`, `button2 = L["Keep current data"]`, `OnAccept`: `RestoreFormer()` then
  `ReloadUI()`, `OnCancel`: `DropFormer()`, `timeout = 0`, `whileDead = true`, `hideOnEscape = false`,
  `preferredIndex = 3`). In the slash command, normalise `msg` first, then refuse with `f.disabled` unless
  `f.resetAllowed` and `msg` is `reset` or `reset all`
- [X] T018 [P] [US2] Strings in `Locales/frFR.lua` (English key = first text, French = second), lines split
  with `..` under 120 characters:
  - failure: "Forever Quest Planner is disabled: its saved data could not be converted to this
    version.\nError: %s\nYour data is unchanged, and a copy of it is kept. Ways out, in this order:\n1.
    Install the previous version of the addon back.\n2. Or wait for a fixed version, and report this
    error.\n3. Or type /fqp reset: erases every character's settings, quest lists, Roadbooks and captures;
    what the addon learned in game is kept.\n4. Only if that is not enough, /fqp reset all: also erases
    what was learned in game (zone passes, teleport arrivals, hearthstone places, mount speeds)." →
    "Forever Quest Planner est désactivé : ses données sauvegardées n'ont pas pu être converties pour cette
    version.\nErreur : %s\nTes données sont inchangées et une copie en est gardée. Pour en sortir, dans cet
    ordre :\n1. Réinstalle la version précédente de l'addon.\n2. Ou attends une version corrigée, et
    signale cette erreur.\n3. Ou tape /fqp reset : efface les réglages, listes de quêtes, Roadbooks et
    captures de tous les personnages ; ce que l'addon a appris en jeu est gardé.\n4. Seulement si cela ne
    suffit pas, /fqp reset all : efface aussi ce qui a été appris en jeu (passages de zone, arrivées de
    téléportation, lieux de pierre de foyer, vitesses de monture)."
  - short failed line: "Forever Quest Planner is disabled (see the message at login): only /fqp reset and
    /fqp reset all work." → "Forever Quest Planner est désactivé (voir le message à la connexion) : seuls
    /fqp reset et /fqp reset all fonctionnent."
  - former still failing: "The copy of your former data still cannot be converted (error: %s): it stays
    kept. The addon works with the current data." → "La copie de tes anciennes données ne peut toujours
    pas être convertie (erreur : %s) : elle reste gardée. L'addon fonctionne avec les données actuelles."
  - popup: "A copy of your former data was kept when an update could not convert it; it can now be
    converted.\n\nGet it back in place of the current data? The current data of every character
    (settings, quest lists, Roadbooks) and what was learned in game since are then replaced, and the
    interface is reloaded. Whatever the answer, the copy is then deleted." → "Une copie de tes anciennes
    données a été gardée quand une mise à jour n'a pas pu les convertir ; elle peut maintenant être
    convertie.\n\nLa récupérer à la place des données actuelles ? Les données actuelles de tous les
    personnages (réglages, listes de quêtes, Roadbooks) et ce qui a été appris en jeu depuis sont alors
    remplacés, et l'interface est rechargée. Quelle que soit la réponse, la copie est ensuite supprimée."
  - "Get it back" → "Récupérer"; "Keep current data" → "Garder les données actuelles"

**Checkpoint**: T012–T014 green; US1 tests still green

---

## Phase 5: User Story 3 - Data from a newer version (P3)

**Goal**: newer data untouched, addon disabled with both versions, no reset

**Independent Test**: settings at `Current + 1` (quickstart.md, row US3)

### Tests for User Story 3

- [X] T019 [US3] Newer section of `tests/test_migrations.lua` (TS): settings `dataVersion = 4` → same table,
  deep-equal, no backup, one chat line holding `4` and `3`, `/fqp hearth` prints it again, `/fqp reset`
  shows no popup; questLogs `dataVersion = 3` alone → same outcome with `3` and `2`; settings newer and
  questLogs failing (TS-fail variant on questLogs) → newer message, no backup

### Implementation for User Story 3

- [X] T020 [US3] In `SavedData.lua` `PrepareSaved`: before any commit or backup, a set answering
  `"newer"` returns `{ state = "newer", version = v, current = c }` (newer wins over failed)
- [X] T021 [US3] In `Events.lua` `PLAYER_LOGIN`: state `newer` → `f.disabled =
  L[<newer message>]:format(version, current)`, `f.resetAllowed = nil`, `f:UnregisterAllEvents()`, print
  `f.disabled` in red, return
- [X] T022 [P] [US3] String in `Locales/frFR.lua`: "Forever Quest Planner is disabled: its saved data was
  written by a newer version of the addon (data format %d, this version knows up to %d). Install the
  newer version back; your data is unchanged." → "Forever Quest Planner est désactivé : ses données
  sauvegardées ont été écrites par une version plus récente de l'addon (format de données %d, cette
  version connaît jusqu'au %d). Réinstalle la version plus récente ; tes données sont inchangées."

**Checkpoint**: T019 green; earlier tests green

---

## Phase 6: User Story 4 - Old captures still usable by the test bench (P4)

**Goal**: captures stamped, one per character, migrated in memory by the bench

**Independent Test**: bench on a former capture, file unchanged (quickstart.md, "Test bench")

### Tests for User Story 4

- [X] T023 [US4] Capture section of `tests/test_migrations.lua`: `ns.SaveCapture({ char = "A-R" })` →
  `ForeverQuestPlannerBench["A-R"].version == Migrations.Current("capture")`; a second capture of `"A-R"`
  replaces it; a capture of `"B-R"` keeps `"A-R"` (FR-012); a login with a bench of version 1 or none
  leaves `ForeverQuestPlannerBench` the same table, unchanged (FR-011)

### Implementation for User Story 4

- [X] T024 [US4] In `SavedData.lua`: add `SaveCapture(P)`: `P.version = Migrations.Current("capture")`,
  `ForeverQuestPlannerBench` made a table if needed, `ForeverQuestPlannerBench[P.char] = P`; export it
  (data-model.md "Sets of saved data": capture row)
- [X] T025 [US4] In `Problem.lua`: remove `K.BENCH_VERSION`; `Geo.BenchDump` builds `P` without `version`;
  `Pb.Run` calls `SaveCapture(P)` (imported from `ns`) instead of writing `ForeverQuestPlannerBench`;
  update the header comment if it names the version
- [X] T026 [US4] In `tools/bench.lua`: load `Migrations.lua` into the same `ns` as `Solver.lua` through one
  local helper `LoadAddonFile(name)` used for both; after `LoadProblem`, `P = Migrations.Run("capture",
  P)`; on `"newer"` call `fail(string.format("capture format %d is newer than this bench's (%d)", v, c))`;
  on `"failed"` call `fail(msg)`; never write the file read

**Checkpoint**: T023 green; quickstart "Test bench" passes

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T027 [P] In `CLAUDE.md`: new file-table row before `SavedData.lua`: "`Migrations.lua` | saved data
  structure steps and engine in pure Lua (no game API, also loaded by `tools/bench.lua`): sets
  `Migrations.sets` (settings, questLogs, capture), `Current`, `Run`, `Copy`"; `SavedData.lua` row:
  replace "format numbers, erasing (`EraseData` / `CheckDataVersion`)" by "migration at load
  (`PrepareSaved`, kept copy `ForeverQuestPlannerBackup`: `RestoreFormer` / `DropFormer`), roots stamped
  (`QuestLogsRoot`), captures (`SaveCapture`), erasing (`EraseData`)"; in "Sharing names", replace the
  sentence on `DATA_VERSION` / `LEARNED_VERSION` by "Each set of saved data carries its structure version;
  a change of structure adds a step to `Migrations.sets` (`Migrations.lua`) with its test in
  `tests/test_migrations.lua`."
- [X] T028 [P] In `README.md` "Saved data": replace the first paragraph and the two bullets by: updates
  convert the saved data at login, whatever version saved it; the two contents kept (characters' data,
  what was learned in game) as bullets unchanged in substance; if a conversion fails, nothing is changed, a
  copy is kept, the addon disables itself and the chat gives the ways out; `/fqp reset` and
  `/fqp reset all` still work then; data saved by a newer version is left untouched and the addon asks for
  that version. Keep the last line on `/fqp reset` / `/fqp reset all`
- [X] T029 Run `tools/test.sh` (OK expected), then the quickstart.md "Test bench" check:
  `tools/bench_compare.sh` on every case of `tools/cases/` and `git status --short tools/cases` (no change)

---

## Dependencies & Execution Order

- Setup (T001–T003) → Foundational (T004–T005) → US1 (T006–T011) → US2 → US3 → US4 → Polish
- US2 and US3 build on `PrepareSaved` (T008) and the login handler (T010); US4 depends only on the engine
  (T005) and `SavedData.lua` existing changes; it can follow US1 directly
- Within a story: tests first (they fail), then code; the same file (`SavedData.lua`, `Events.lua`,
  `tests/test_migrations.lua`) is never edited by two tasks at once

### Parallel Opportunities

- T002, T003 beside T001
- T007 beside T006; T011 beside T008–T010
- T018 beside T015–T017; T022 beside T020–T021
- T027, T028 together

## Parallel Example: User Story 1

    Task: "Login section of tests/test_migrations.lua" (T006)
    Task: "Adapt tests/test_saved_data.lua" (T007)
    then T008 → T009 → T010, with T011 alongside

## Implementation Strategy

1. Setup + engine (T001–T005): nothing changes for the player
2. US1: the MVP; the addon no longer erases, data migrated silently (`tools/test.sh` OK)
3. US2: safety on failure; US3: newer data; US4: bench
4. Polish; then, after merge, `/speckit-constitution` PATCH removing the transition clause of "Saved Data
   Migrations" (not a task of this feature)

## Notes

- No step is shipped: the engine is exercised through TS only
- Commit only when the maintainer asks; message `Saved data: …`, ending with the Co-Authored-By line
