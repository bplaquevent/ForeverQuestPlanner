# Research: Saved Data Migrations

## R1. Reusable components

- Decision: no library; a small engine in `Migrations.lua`.
- Rationale: AceDB-3.0 (the common saved-data library) manages defaults, profiles and namespaces, not
  versioned forward steps; QuestieDB and OpenMap offer nothing for our data. Adding a library for ~60
  lines of engine would add a dependency for no gain (V, VIII).
- Alternatives considered: AceDB-3.0 (does not meet the need, would change how every file reads its data).

## R2. Where the steps and the engine live

| Alternative | II | VI SOLID | VII DRY | VIII KISS | IX Hexagonal | XI Practices |
|---|---|---|---|---|---|---|
| **A. `Migrations.lua`, pure Lua, in the `.toc`, loaded by the bench (chosen)** | ✓ | ✓ one reason to change | ✓ one list for game and bench | ✓ | ✓ no game API | ✓ same as `Solver.lua` |
| B. In `SavedData.lua` | ✓ | ✗ mixes globals and steps | ✗ bench cannot load it (game API at load): steps copied | ✓ | ✗ | ✗ |
| C. Steps of captures in `tools/bench.lua` | ✓ | ✓ | ✗ two lists (FR-011 "same steps") | ✓ | ✓ | ✗ |

- Decision: A. Principles: VII (FR-011), IX, XI.

## R3. Where a set records its version

| Alternative | VI | VII | VIII | X | Edge "partly one structure" |
|---|---|---|---|---|---|
| **A. In the set's own root (chosen)** | ✓ | ✓ | ✓ | ✓ file header | ✓ erasing a set erases its version with it |
| B. A table of versions in `ForeverQuestPlannerSettings` | ✗ one set knows the others | ✓ | ✓ | ✗ | ✗ `/fqp reset` clears the quest log images but not their version entry |

- Decision: A. Field names: `dataVersion` for the player's data (already there) and the quest log images
  (`ForeverQuestPlannerDB.dataVersion`, beside the character keys `Name-Realm`, which always hold a `-`);
  `version` for a capture (already there). No field renamed: no change of form.

## R4. The player's data: one set or two (characters / learned)

| Alternative | VII | VIII | Feature 002 | `/fqp reset` |
|---|---|---|---|---|
| **A. One set, one `dataVersion` (chosen)** | ✓ | ✓ | ✓ moves mount speed and bind from `learned` to `chars` in one step | keeps `learned` with its version (R8) |
| B. Two sets (`dataVersion`, `learnedVersion`) as today | ✓ | ✗ two engines runs on one variable | ✗ a step needs the other set's data | ✓ |

- Decision: A, as the spec's Key Entities define the player's data. `learnedVersion` is no longer read nor
  written; files keep it until the first step of the player's data (feature 002) removes it.

## R5. When the migration runs

| Alternative | II | FR-002 "before anything reads" | XI |
|---|---|---|---|
| **A. `ADDON_LOADED` of this addon (chosen)** | ✓ documented moment the saved variables are available | ✓ before every other event handled by the addon (`SPELLS_CHANGED`, `QUEST_LOG_UPDATE` can come before `PLAYER_LOGIN`) | ~ new event, same handler table |
| B. `PLAYER_LOGIN` as today | ✓ | ✗ earlier events reach handlers that read the data | ✓ |

- Decision: A. Messages and the popup wait for `PLAYER_LOGIN` (the chat and the interface are ready then):
  the result of the migration is kept in memory until then. Until the migration succeeded, the event
  handler dispatches nothing but `ADDON_LOADED` and `PLAYER_LOGIN`.

## R6. Atomicity

- Decision: each live set is run on a deep copy; the copies replace the globals only when every set
  succeeded (FR-006, edge case "failure in a later step"). A set already current is not copied (no step):
  it is only stamped at commit when it had no version.
- Rationale: transaction of schema migrations (X); KISS: no rollback code, the originals are never touched.
- Errors: the engine calls each step through `xpcall(..., debug.traceback)` and returns the error with the
  set, the step and the trace; the caller tells it (constitution, Code Rules: a call that tells its own
  message).
- `PrepareSaved` itself is called through `ns.Guard` (Code Rules): an error outside a step is told in
  the chat, and no result is taken as a failed migration.

## R7. The kept copy

| Alternative | VI | VIII | Survives `/fqp reset [all]` | Older version installed back |
|---|---|---|---|---|
| **A. New saved variable `ForeverQuestPlannerBackup` (chosen)** | ✓ apart from the data it saves | ✓ | ✓ erase does not touch it | a version before this feature does not declare it: the copy is dropped (the live data is intact) |
| B. A field of `ForeverQuestPlannerSettings` | ✗ | ✗ every erase must carry it over | ✓ only if carried | dropped by an old `/fqp reset` |

- Decision: A. Content: deep copies of the live sets as they were, `made` (date), `erased` (set by an
  erase). Not replaced by a later failure (edge case: the first copy holds the oldest data). Captures are
  not in it (spec).
- "Erased meanwhile" (FR-009) is known by `erased`, set by `EraseData` when a copy exists: no guess by
  comparing data.
- On the fixed version: the live data migrates first; then, if `erased`, the copy is migrated in memory and
  the player is asked (popup without Escape: only the two buttons answer; no answer = asked again at the
  next login). Yes: the migrated copy replaces the live data, the copy is deleted, the interface reloads.
  No: the copy is deleted. Without `erased`: the copy is deleted.
- Decision not written in the spec (to validate with this plan): if the copy itself still fails to
  migrate on the fixed version, it is kept, the player is told once with the error, the addon works with
  the current data, and nothing is asked.
- Accepted: a version before this feature does not declare `ForeverQuestPlannerBackup`, so installing
  it back drops the copy (the live data stays intact). This only matters once a step exists, and the
  previous version will then have the mechanism (feature 002 on).

## R8. Erase keeps the version of what it keeps

- Decision: `EraseData` writes a new root holding what is kept; its `dataVersion` is the former one when
  something is kept (`/fqp reset` keeps `learned`), the current one when nothing is kept (`/fqp reset all`).
  `ForeverQuestPlannerDB` and `ForeverQuestPlannerBench` are set to nil by `/fqp reset` as today.
- Rationale: while disabled by a failure, `learned` may be in a former structure: stamping it current would
  skip its steps. The next login migrates it again; if its step still fails, `/fqp reset all` is the next
  way out, as the message says.

## R9. Captures

- Decision: the capture set keeps its field `version` and its numbering: the mechanism's first capture
  version is 2 (the current `K.BENCH_VERSION`); a capture without `version` is taken as that first
  version, as the bench does today; a capture numbered below 2 is taken as 2 too (data-model.md version
  rule). Rationale: renumbering would rewrite every case of `tools/cases/`
  (change of form, VIII). This differs from the spec assumption "version 1 of each set" only in the
  number.
- Stored through `SavedData.SaveCapture(P)`: stamps `P.version`, keeps one capture per character
  (`ForeverQuestPlannerBench[P.char]`, FR-012).
- The bench migrates the capture in memory (`Migrations.Run("capture", P)`); a newer one stops the bench
  with both versions; the file is never written (`--save` writes a new case file, already in the current
  structure).

## R10. Disabled state and commands

- Decision: two causes of disabling by the saved data: `newer` (FR-010) and `failed` (FR-007). The long
  message is printed once at `PLAYER_LOGIN`; any other `/fqp` command prints a short line pointing to it.
  `/fqp reset` and `/fqp reset all` stay available only for `failed` (FR-008): for `newer`, `/fqp reset`
  would keep `learned` of a structure this version does not know.
