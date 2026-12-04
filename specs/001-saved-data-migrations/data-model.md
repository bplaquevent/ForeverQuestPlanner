# Data Model: Saved Data Migrations

## Sets of saved data

| Set | Global (saved variable) | Version field | First version | Migrated at login |
|---|---|---|---|---|
| `settings`: the player's data | `ForeverQuestPlannerSettings` | `dataVersion` | 1 | yes |
| `questLogs`: quest log images | `ForeverQuestPlannerDB` | `dataVersion` (beside the `Name-Realm` keys) | 1 | yes |
| `capture`: one test bench capture | `ForeverQuestPlannerBench[char]` | `version` | 2 | no (bench, in memory) |

- Current version of a set = first version + number of its steps.
- Version of a set read: absent, or a positive integer below the first version → first version
  (FR-005: data saved before the mechanism); any other positive integer → itself; anything else →
  invalid (treated as a failed migration).
- A set created by the addon is stamped with its current version at creation (`SettingsRoot`,
  the quest log images root, `SaveCapture`).
- `ForeverQuestPlannerSettings.learnedVersion`: no longer read nor written; left in existing files.

## Migration step

- One function per structure change of a set: `steps[i]` takes the set's data in version
  `first + i - 1` and changes it in place into version `first + i`. It receives a deep copy, never the
  live data. It does not write the version field (the engine does).
- Each step has its own test case in `tests/test_migrations.lua` (data before → data expected).

## Kept copy (`ForeverQuestPlannerBackup`)

| Field | Content |
|---|---|
| `settings` | deep copy of `ForeverQuestPlannerSettings` before the failed migration (nil if none) |
| `questLogs` | deep copy of `ForeverQuestPlannerDB` before the failed migration (nil if none) |
| `made` | date of the failure (`date("%Y-%m-%d %H:%M:%S")`) |
| `erased` | true once `/fqp reset` or `/fqp reset all` ran after it |

Not versioned itself: each copied set keeps its own version.

## Login states

    ADDON_LOADED
      any live set newer ............................ NEWER: nothing changed, disabled
      run every live set on copies
        a step fails ................................ FAILED: nothing changed, copy kept (if none yet), disabled
        all succeed: commit (copies replace, versions stamped)
          no kept copy .............................. OK
          kept copy, not erased ..................... OK, copy deleted
          kept copy, erased: migrate the copy
            fails ................................... OK, copy kept, told once
            succeeds ................................ OK, ASK at PLAYER_LOGIN
                                                         yes: copy's sets replace live data, copy deleted, reload
                                                         no:  copy deleted
                                                         no answer: asked again next login
