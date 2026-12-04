# Quickstart: validating saved data migrations

## Prerequisites

Docker running; repository at the root of the branch `001-saved-data-migrations`.

## Automated

    tools/test.sh

Expected: `OK`. `tests/test_migrations.lua` covers, with test steps put in `ns.Migrations` by the harness
(`after["Migrations.lua"]`):

| Scenario | Spec |
|---|---|
| one step behind, several behind, current, no version | US1-1..4, FR-003, FR-005 |
| quest log images migrated | US1-5 |
| step fails at the 2nd of 2: globals unchanged, copy made, disabled, one message, ways out in order | US2-1, US2-2, FR-006, FR-007 |
| `/fqp reset` and `/fqp reset all` while disabled: erase done, copy kept, `erased` set, version kept | US2-3, FR-008 |
| fixed version, not erased: migrated, copy deleted | US2-4 |
| fixed version, erased: asked; yes replaces and reloads; no keeps; copy deleted both times | US2-5, FR-009 |
| failure again with a copy kept: copy not replaced | edge case |
| set newer: nothing changed, disabled, message with both versions; reset refused | US3-1, FR-010 |
| capture: stamped, one per character, migrated in memory, newer refused | US4-1..3, FR-011, FR-012 |

## Test bench (US4)

    tools/bench_compare.sh
    git status --short tools/cases

Expected: every case runs with its routes unchanged; `git status` shows no change of the case files.

## In game (Forever client)

1. Install the branch; log in with existing data: no message, list and Roadbook as before
   (`/dump ForeverQuestPlannerSettings.dataVersion` → 1 after `/reload`).
2. `/fqp dump`, `/reload`: the capture of the character holds `version = 2`.
3. `/run print(debug and debug.traceback ~= nil)` prints `true` (step errors carry their trace; otherwise
   the engine falls back to the message alone).
4. Optional failure rehearsal is covered by the tests only (no failing step is shipped).
