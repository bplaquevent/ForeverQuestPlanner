# Contract: saved data migrations

Terms: kept copy (spec) = `ForeverQuestPlannerBackup`; former data = its sets once migrated.

## `ns.Migrations` (`Migrations.lua`, pure Lua: no game API, loaded by the game and by `tools/bench.lua`)

- `Migrations.sets[name] = { field = "dataVersion" | "version", first = n, steps = { fn, ... } }` for
  `settings`, `questLogs`, `capture`. Adding a structure change = appending one function to `steps`.
- `Migrations.Current(name)` → `first + #steps`.
- `Migrations.Version(name, data)` → the set's version (absent or a positive integer below `first` →
  `first`), or nil if invalid.
- `Migrations.Run(name, data)` →
  - `data` itself when its version is current (nothing copied, nothing written);
  - a migrated deep copy, its version field set to the current version;
  - `nil, "newer", version, current` when the version is beyond the current one;
  - `nil, "failed", message` when the version is invalid or a step raises (message: set, from-version,
    error and trace). The input is never changed.
- `Migrations.Copy(t)` → deep copy of a table of saved data (no cycles: data read from a saved file).

## `SavedData.lua`

- `PrepareSaved()` (at `ADDON_LOADED`) → a state: `{ state = "ok" | "newer" | "failed", version, current,
  error, formerError, askFormer }` following the login states of data-model.md. Commits the live sets only
  on success.
- `RestoreFormer()`: the migrated copy replaces the live sets, the copy is deleted (caller reloads).
- `DropFormer()`: the copy is deleted.
- `EraseData(characters, learnedToo)`: as today, plus: keeps the former `dataVersion` when something is
  kept; marks a kept copy `erased`.
- `SaveCapture(P)`: stamps `P.version`, stores it as the capture of `P.char`, replacing its former one.
- Removed: `CheckDataVersion`, `LEARNED_VERSION`, `DATA_VERSION` (replaced by `Migrations.Current`).

## Player-facing behaviour (`Events.lua`)

| State at login | Chat (once, at `PLAYER_LOGIN`) | `/fqp reset`, `/fqp reset all` | Other `/fqp` |
|---|---|---|---|
| ok | nothing | as today | as today |
| ok, former copy still failing | the error; the copy stays kept; the addon works | as today | as today |
| ok, ask | popup `FQP_FORMER_DATA`: "Get it back" / "Keep current data" | as today | as today |
| newer | disabled; data written by a newer version (both versions); install it back; data unchanged | refused (short line) | short line |
| failed | disabled; the error; data unchanged, copy kept; ways out in order: previous version; wait for a fix and report the error; `/fqp reset` (erases every character's settings, quest lists, Roadbooks and captures, keeps what was learned in game); only if not enough `/fqp reset all` (also erases zone passes, teleport arrivals, hearthstone places, mount speeds) | available, same popups, the copy kept | short line |

## Test bench (`tools/bench.lua`)

- Loads `Migrations.lua` beside `Solver.lua`; after reading a capture (SavedVariables file or case):
  `Migrations.Run("capture", P)`; on `newer`: stops with
  `capture format <v> is newer than this bench's (<current>)`; on `failed`: stops with the error.
  The file read is never written.

## Writing a step (for later features)

1. Append the function to `Migrations.sets[name].steps`.
2. Add its test case to `tests/test_migrations.lua` (data before, data expected).
3. If the step concerns captures, run `tools/bench_compare.sh` (routes unchanged).
