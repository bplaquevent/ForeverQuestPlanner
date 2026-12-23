# Implementation Plan: Stable quest categories

**Branch**: `010-stable-quest-categories` | **Date**: 2026-12-23 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/010-stable-quest-categories/spec.md`

## Summary

The category of a quest is worked out in three places today: `Analyze` (Quest log tab), `Geo.ListCategory` (Roadbook
tab) and `Geo.AvailableGroups` (Available tab), with different rules. One pure rule, `QuestCategory`
(`QuestAnalysis.lua`), replaces them: type and place, Professions, Class, zone, "No zone". It reads neither the
progress, the level nor the other quests. Two functions give it its facts: `LogCategory` for a quest of the log (zone:
its game category), `IdCategory` for the others (QuestieDB); the entries of the Available tab already
hold theirs. The three tabs group with one function and title with another. Findings and alternatives:
[research.md](research.md); shapes: [data-model.md](data-model.md).

## Technical Context

**Language/Version**: Lua 5.1 (World of Warcraft Classic-era client 1.60.1, Interface 16001)

**Primary Dependencies**: QuestieDB (zone, type and givers of a quest); the game's quest log (`C_QuestLog.GetInfo`)

**Storage**: no change of the saved data (the capture already holds the game category, `zone`); no migration

**Testing**: `tests/test_*.lua` with `tests/harness.lua`; `tools/test.sh` in Docker

**Target Platform**: the Forever server's game client

**Project Type**: game addon

**Performance Goals**: no slower display: the Roadbook tab no longer analyses the whole log to file its quests, the
Available tab reads no more data than today

**Constraints**: Lua limits (200 locals, 60 upvalues); lines of 120 characters at most

**Scale/Scope**: 9 code files, 40 quests in the log at most, every available quest in the Available tab

## Constitution Check

*GATE: passes before research and after design.*

| Principle / rule | Compliance |
|---|---|
| I OWASP | No input, exposure or supply chain change: not applicable |
| II Platform docs | Header lines of `C_QuestLog.GetInfo` (`isHeader`, `title`), already captured by `Snapshot` |
| III Lua 5.1 | Plain tables and functions; no later feature |
| IV Protocols | Conventional Commits; `feat`: minor version at release |
| V Reusable components | Reuses `LogKind`, `IdKind`, `KindTitle`, `Geo.WithLevel`, `Geo.SkillNeed`; no library needed |
| VI SOLID | The rule, its facts, the grouping and the title are apart, each with one reason to change |
| VII DRY | One rule, one grouping, one title and one turn-in line for every tab |
| VIII KISS | Three categories, a threshold and the mixed groups removed; no new option |
| IX Hexagonal | `QuestCategory` is pure; the game and QuestieDB are read by its callers |
| X Known architectures | Mail folders and labels: the category is the folder, the state a label the filters select |
| XI Project practices | Same split as `LogKind` / `IdKind` (quest in the log / out of it), in the same file |
| Dependencies | QuestieDB called directly, no copy |
| Game Data | No list added, no quest special-cased (1434 and 1435 follow the general rule) |
| Saved data | No structure change |
| Code rules | Imports and exports by `ns.X`; unused translations removed |
| Tests | Every acceptance scenario tested before the code |

### Decision 1: where the category is worked out

| Alternative | VI SOLID | VII DRY | VIII KISS | IX Hexagonal | XI Practices | Verdict |
|---|---|---|---|---|---|---|
| A. One pure rule fed by the log or by QuestieDB | ✓ | ✓ | ✓ | ✓ | ✓ as `LogKind` / `IdKind` | **Chosen** |
| B. Remove the categories in each tab, keep three rules | ✓ | ✗ three rules | ✓ smallest change | ✓ | ✓ | Rejected: FR-006 |
| C. Save the category of a quest when first seen | ✗ a cache to maintain | ✓ | ✗ migration | ✗ | ✗ | Rejected |

The other principles do not tell these alternatives apart.

### Decision 2: a place whose quests have several types

| Alternative | VII DRY | VIII KISS | XI Practices | Spec | Verdict |
|---|---|---|---|---|---|
| A. One category for each type and place | ✓ | ✓ mixed groups removed | ✓ Quest log tab | ✓ | **Chosen by the maintainer** |
| B. One for each place, naming its types | ✓ | ✗ title from the group | ✓ Available tab | ✗ FR-005 | Rejected |

The other principles do not tell these alternatives apart.

## Project Structure

### Documentation (this feature)

~~~text
specs/010-stable-quest-categories/
├── spec.md
├── checklists/requirements.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md   # /speckit-tasks
~~~

No `contracts/`: nothing is exposed outside the addon.

### Source Code (repository root)

~~~text
QuestAnalysis.lua    # QuestCategory, LogCategory, IdCategory, GroupByCategory, CompareCategories; Analyze
Core.lua             # comment of K.KIND_ORDER
Custom.lua           # Geo.ListCategory, Geo.RoadbookCategories
Planner.lua          # Geo.AvailableGroups (GroupKinds removed)
UI/QuestDesc.lua     # Geo.CategoryTitle, Geo.TurnInLine
UI/Tabs.lua          # RenderTodo, RenderAvailable
UI/Window.lua        # RoadbookQuestText, Geo.RoadbookQuestItems
UI/ListEngine.lua    # CAT_COLORS
Locales/frFR.lua     # unused keys removed
README.md, CLAUDE.md # categories described
tests/test_quest_categories.lua   # new
tests/test_quest_kinds.lua, test_capture_analysis.lua, test_game_data.lua, test_ui.lua   # adapted
~~~

**Structure Decision**: the existing files; the rule stays beside `LogKind` / `IdKind`, which feed it.

## Complexity Tracking

No violation.
