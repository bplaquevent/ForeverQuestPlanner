# Tasks: Stable quest categories

**Input**: Design documents from `/specs/010-stable-quest-categories/` (spec.md, plan.md, research.md, data-model.md,
quickstart.md)

**Tests**: required by the constitution (a change of the game logic comes with its test), written first.

**Format**: `- [ ] T### [P?] [Story?] Description with file path`

**Full check** below means `tools/check.sh && tests/run.sh` in the test image. In this worktree `tools/test.sh` cannot
see the Git folder: run its `docker run` command with `-v <repository>/.git:<repository>/.git:ro` added.

## Phase 1: Setup

- [X] T001 In game, with the version installed today (maintainer): step 3 of
  `specs/010-stable-quest-categories/quickstart.md` for the game category only: the same before and
  after the objectives of a quest are done, if possible for a quest turned in in another zone. If it changes, stop:
  FR-004 goes back to `/speckit-specify`.
  Checked by the maintainer on 2026-12-23: the game category does not change.

---

## Phase 2: Foundational (blocks every story)

**Purpose**: the one rule, its facts, the grouping, the title and the turn-in line (data-model.md, "Rule", "Grouping",
"Display").

### Tests (write first, they MUST fail before T004)

- [X] T002 New `tests/test_quest_categories.lua`, on `H.session` with the fakes of `tests/test_quest_kinds.lua`
  (QuestieDB by tables, `env.C_QuestLog`, `env.C_Map.GetAreaInfo`, `env.Enum.QuestTag`). Checks:
  - `QuestCategory("raid", "X", true, true, "Z")` -> "raid", "X"; `("pvp", nil)` -> "pvp", "JcJ";
    `(nil, nil, true, true, "Z")` -> "prof", `L["Professions"]`; `(nil, nil, false, true, "Z")` -> "class",
    `L["Class"]`; `(nil, nil, false, false, "Z")` -> "zone", "Z"; no zone -> "zone", `L["No zone"]`;
  - `LogCategory`: `{ id, zone = "Désolace", mapZone = "Orgrimmar" }` -> "zone", "Désolace"; the same result with
    `complete = true`, with `level = 60` for a character of level 30, and with another `mapZone`;
  - `IdCategory`: `zoneOrSort` of a zone -> that zone; a negative one of no class nor profession -> the zone of the
    giver (`startedBy` with a faked NPC spawn); a key of `ns.SORT_PROFESSION` -> "prof"; one of `ns.SORT_CLASS` ->
    "class"; no data -> `L["No zone"]`;
  - a class quest whose `zoneOrSort` is an instance (`requiredClasses` of one class) -> "dungeon" and the instance, by
    `IdCategory` and by `LogCategory` (US3 scenario 2);
  - `GroupByCategory`: categories in the order met, quests in the order given, `key` as in data-model.md;
    `CompareCategories`: "done", then "zone" / "prof" / "class" by number of quests, then "dungeon" / "raid" / "pvp";
    same number: by name, then by key;
  - `Geo.CategoryTitle` with `Geo.WithLevel` faked to add " [n]": "Donjon : X [n]", "Z [n]", and `L["Class"]` alone;
  - `Geo.TurnInLine(id, q)`: holds `L["Turn in to: "]` and the finisher's name; without a finisher, `q.zone`; with
    `Geo.SkillNeed` returning a need, holds `Geo.SkillNeedText(need)`.
- [X] T003 [P] `tests/test_quest_kinds.lua`: the check "former capture (instance, no kind): dungeon" becomes "the map
  alone does not make a dungeon" and expects nil (research.md R3); "category of a kind" calls `QuestCategory("raid",
  "X")` and `QuestCategory("pvp", nil)`.

### Implementation

- [X] T004 `QuestAnalysis.lua`:
  - `LogKind`: `kind = q.gameKind or (instance and "dungeon") or nil`, place `instance or q.zone`; header comment
    updated (the map of the quest is not read: it may follow the step in progress);
  - `QuestCategory(kind, place, isProf, isClass, zone)`, pure; its results follow data-model.md `Category.kind` and
    data-model.md `Category.name`; `K.LATER_GAP` removed;
  - local `LogClassProf(q)` -> isClass, isProf: the two expressions of `Analyze` moved there, called by `Analyze` too;
  - `LogCategory(q)` and `IdCategory(id)` (the end of today's `Geo.ListCategory` moved here; import `GiverText`);
  - `GroupByCategory(quests, categoryOf)`, the key as data-model.md `Category.key`; `CompareCategories(x, y)`, with a
    local rank table: done 1; zone, prof and class 2; dungeon, raid and pvp 3;
  - `ns.CompareCategories`, `ns.GroupByCategory`, `ns.IdCategory` and `ns.LogCategory` exported at the end.
- [X] T005 `UI/QuestDesc.lua`: `Geo.CategoryTitle(kind, name)` (`K.KIND_LABEL[kind]`: `Geo.WithLevel` of
  `KindTitle({ kind }, name)`; "zone": `Geo.WithLevel(name, name)`; else `name`) and `Geo.TurnInLine(id, q)` (the two
  expressions of the "To turn in" category of `UI/Tabs.lua`, the finisher by `TurnInText(id)`); import `KindTitle` and
  `TurnInText`. T002 and T003 green (`lua5.1 tests/test_quest_categories.lua`).

**Checkpoint**: the rule is there; `Analyze` and `Geo.ListCategory` still call it the old way, so the full check is
only expected green at the end of Phase 3.

---

## Phase 3: User Story 1 - A quest stays in its category while it progresses (Priority: P1) 🎯 MVP

**Goal**: the Quest log and Roadbook tabs file every quest by the rule; "To turn in" and "Later" are gone (FR-001,
FR-003 to FR-005, FR-007 to FR-010).

**Independent Test**: the US1 checks of `tests/test_quest_categories.lua`; quickstart.md steps 1 to 5.

### Tests for User Story 1 (write first, they MUST fail before T008)

- [X] T006 [US1] `tests/test_quest_categories.lua`, tabs: `ns.RenderList` replaced after `UI/ListEngine.lua` to keep the
  `items`, `ns.panels.groups = {}`, `Geo.CustomBulkButtons`, `Geo.CustomButton` and `Geo.QuestTitle` stubbed. A log of a
  zone quest, a dungeon one, a profession one and a class one. Checks:
  - scenarios 1 and 2: keys of the headers of `ns.RenderTodo(ns.Analyze())` noted, every quest made complete, captured
    again (`ns.Snapshot()`): same keys, none "turnin", and each line holds `L["Turn in to: "]`;
  - scenario 3: `Geo.SkillNeed` returning a need: its text is in the line;
  - scenario 4 (FR-008): `ns.journalStates.turnin = true` with one complete quest: its category alone, with that quest
    alone;
  - FR-009: a zone quest of level 60 at level 30 is under its zone; the character at level 58: same key;
  - Roadbook: `Geo.RoadbookCategories` of the same quests (`log` set): same keys before and after; a quest turned in is
    under "done", first in the list; `Geo.RoadbookQuestItems` shows `L["Turn in to: "]` for a complete quest;
  - a quest recommended for abandoning, and a failed one, stay in their category; a complete one is never in
    `Analyze().abandon`;
  - a quest unknown to QuestieDB is under its game category; without one, under `L["No zone"]`;
  - FR-011, on both tabs: the number of quests in the label of a category; its level range (`Geo.WithLevel` faked);
    `Geo.CustomBulkButtons` receives exactly its quests and gives its buttons (Roadbook: "Remove all" only, none on
    "done"); its `key` is the same at the next display, so that it stays folded or unfolded.
- [X] T007 [P] [US1] Existing tests to the new shape of `Analyze()` (data-model.md, "Analyze() result"):
  `tests/test_quest_kinds.lua` section 11 reads `a.categories` whose kind has a `K.KIND_LABEL` (same expected text);
  `tests/test_capture_analysis.lua` `count(a)` adds the quests of `a.categories`; `tests/test_game_data.lua` `offHand`
  reads `ns.Analyze().categories[1].quests[1]`; `tests/test_ui.lua` its two fake categories become
  `kind = "zone", name = "Z", key = "zone:Z"`.

### Implementation for User Story 1

- [X] T008 [US1] `QuestAnalysis.lua` `Analyze`: result `{ abandon = {}, categories = {} }` and `count`; every copied
  quest goes into one list; the recommendation for abandoning is worked out only `if not q.complete`; then `categories =
  GroupByCategory(list, LogCategory)` sorted by `CompareCategories`, the quests by level where `K.KIND_LABEL[c.kind]`.
  `byInstance`, `byZone`, `turnIn`, `groups`, `instances` and `later` removed; section title and comments updated.
- [X] T009 [US1] `UI/Tabs.lua` `RenderTodo`: one loop on `a.categories` calling `category(c)` (kind `c.kind`, key
  `c.key`, label `Geo.CategoryTitle(c.kind, c.name)`); line under the title: `Geo.TurnInLine(q.id, q)` when
  `q.complete`, else the remaining objectives. `placeDetail`, `singles` and the calls for "turnin", "singles" and
  "later" removed.
- [X] T010 [US1] `Custom.lua`: `Geo.ListCategory(it)` -> "done" if `IsCompleted(it.id)`, else `LogCategory(it.log)` when
  `it.log`, else `IdCategory(it.id)`; `Geo.RoadbookCategories`: `GroupByCategory(quests, Geo.ListCategory)` sorted by
  `CompareCategories`, then the order of the quests in each category as today; no more call to `Analyze` (research.md
  R6), no singles; both header comments rewritten; unused imports removed (`Analyze`, `IsClassMeta`, `IsProfMeta`,
  `QuestCategory`, `QuestMeta`).
- [X] T011 [US1] `UI/Window.lua`: `RoadbookQuestText` adds `Geo.TurnInLine(it.id, q)` after the status line when
  `q and q.complete` and not `it.done`; `Geo.RoadbookQuestItems`: label `L["Turned in"]` for "done", else
  `Geo.CategoryTitle(c.kind, c.name)`; the `LABEL` table removed.
- [X] T012 [US1] `UI/ListEngine.lua` `CAT_COLORS`: `prof` added with the colour of `class`; `singles` and `later`
  removed; `turnin` kept ("Around me"). T006 and T007 green, then the full check green.

**Checkpoint**: the Quest log and Roadbook tabs work on the new rule; the Available tab is as before.

---

## Phase 4: User Story 2 - A category does not depend on the other quests (Priority: P1)

**Goal**: a zone with one quest has its own category (FR-002). The grouping of Phase 3 gives it; this phase proves it
and removes what is left of the former categories.

**Independent Test**: the US2 checks of `tests/test_quest_categories.lua`; quickstart.md step 6.

- [X] T013 [US2] `tests/test_quest_categories.lua`, on both tabs: scenario 1: a zone with a single quest has the header
  "zone:<its zone>", titled by `Geo.CategoryTitle`; scenario 2: two quests of a zone, one removed from the log: the
  key of the other is unchanged, and those of every other quest too (SC-002); scenario 3: `State.todoQuery` keeping one
  quest of two: same key. If one fails, correct T008 to T010, not the test.
- [X] T014 [US2] `Locales/frFR.lua`: keys "Doable single quests" and "Later - level too high" removed; `grep -rn` of
  both texts and of `LATER_GAP` in the Lua files finds nothing. Full check green.

**Checkpoint**: no quest moves because of another one.

---

## Phase 5: User Story 3 - The same category in every tab (Priority: P2)

**Goal**: the Available tab files its quests by the same rule and titles them the same way (FR-006).

**Independent Test**: the US3 checks of `tests/test_quest_categories.lua`; quickstart.md step 7.

### Tests for User Story 3 (write first, they MUST fail before T017)

- [X] T015 [US3] `tests/test_quest_categories.lua`: for a zone quest, one whose zone is its giver's, a dungeon one, a
  class one, a profession one and a class one done in a dungeon: the key by `Geo.AvailableGroups("all")` (entries made
  by `ns.CheckAvailable(id, ns.BuildScanContext())`, their `kind` by `ns.IdKind` as the scan sets it), by `IdCategory`
  and, once in the log with the same zone as game category, by `LogCategory` are the same (scenarios 1 to 3); with
  another game category: the one of the log in the Quest log and Roadbook tabs (scenario 4); same key under every
  filter that keeps the quest: "all", "zone", "dungeon", "pvp", "class" and "custom" (FR-005); a quest whose type comes
  after a first display: under its zone, then under its type (FR-005, allowed move); FR-011: the number, the level range
  and the two buttons of a category of the Available tab, by `ns.RenderAvailable()`.
- [X] T016 [P] [US3] `tests/test_quest_kinds.lua` section 9: the helper writes `name=kind:number` from `g.quests`.
  Expected, same entries:
  - all: `Bassin=dungeon:1 Coeur=raid:1 La Mine=dungeon:1 Foret=zone:1 Bassin=pvp:1 Foret=pvp:1 Sombrelances=pvp:1`;
  - dungeon: `Bassin=dungeon:1 Coeur=raid:1 La Mine=dungeon:1`;
  - pvp: `Bassin=pvp:1 Foret=pvp:1 Sombrelances=pvp:1`;
  - mixed: `Lieu=dungeon:1 Lieu=raid:1 Plaine=dungeon:1 Lieu=pvp:1 Plaine=pvp:1`.

### Implementation for User Story 3

- [X] T017 [US3] `Planner.lua` `Geo.AvailableGroups`: `Select(e)` returns only whether the filter keeps the entry; the
  entries kept go through `GroupByCategory` with the category of an entry (data-model.md, "Rule", last line); order:
  class, prof, dungeon and raid, zone, pvp, then `Normalize(name)`, then `key`; returns the categories
  (`{ kind, name, key, quests }`) and the number of quests. `GroupKinds`, `special`, `Place`, `ClassOrPlace` and the
  import of `SetKinds` removed; import `GroupByCategory` and `QuestCategory`; header comment rewritten.
- [X] T018 [US3] `UI/Tabs.lua` `RenderAvailable`: `g.quests` for `g.list`, key `g.key`, title
  `Geo.CategoryTitle(g.kind, g.name)`; imports `KindNames` and `KindTitle` removed. `QuestAnalysis.lua`: `KindNames` no
  longer exported. `Core.lua`: comment of `K.KIND_ORDER` without "the first one also colours and places a set".
- [X] T019 [US3] `Locales/frFR.lua`: keys "Other" and "%s (%s)" removed, once `grep` finds no other use. T015 and T016
  green, then the full check green.

**Checkpoint**: the three tabs give the same category.

---

## Phase 6: Polish

- [X] T020 [P] `README.md` (FR-012): Roadbook tab (**Turned in** first, then zones, professions and class, then
  dungeons, raids and PvP; a quest ready to turn in stays in its category and tells whom to turn it in to); "Dungeon,
  raid and PvP quests" (one category for each type and place); "Quest log" (the category never depends on the progress
  or the level; zone: the category of the game's quest log); "Available" (same categories; the sentence on the title
  naming every kind removed).
- [X] T021 [P] `CLAUDE.md`, rows of `QuestAnalysis.lua` (rule `QuestCategory`, facts `LogCategory` / `IdCategory`,
  `GroupByCategory`, `CompareCategories`, `Analyze().categories`; `KindNames` removed), `Custom.lua`
  (`Geo.ListCategory`), `Planner.lua` and `UI/QuestDesc.lua` (`Geo.CategoryTitle`, `Geo.TurnInLine`).
- [X] T022 Full check green; `tools/bench_compare.sh`: 0 differences (the solver is not touched).
- [X] T023 In game, `tools/install.sh` then `specs/010-stable-quest-categories/quickstart.md` steps 1 to 8 (maintainer).
  Checked by the maintainer on 2026-12-24, step 9 (Phase 7) too.
- [X] T024 Commits on the maintainer's request: `docs(spec): specify, plan and split stable quest categories`
  (`specs/`), `fix(ui): file a quest under the same category at every stage` (code, tests, `README.md`, `CLAUDE.md`);
  after T023, `chore(release)` with the next patch version (a correction, decided by the maintainer on 2026-12-24) (`ForeverQuestPlanner.toc`), merge `--no-ff` into `main`,
  annotated tag, push on request. If branch 009 was merged first: `main` merged here and T022 run again before.

---

## Phase 7: Order of the categories and seasonal quests (FR-003, FR-013; research.md R5, R9)

Asked by the maintainer in the in-game check (T023), before T024 ends.

- [X] T025 Tests first: `tests/test_quest_categories.lua` (rule and facts of "event", order of the three tabs),
  `tests/test_quest_kinds.lua` section 9 (new order).
- [X] T026 `QuestData.lua` `IsEventMeta(m)`; `QuestAnalysis.lua` `QuestCategory` (`isEvent`), `LogCategory`, `IdCategory`,
  `CompareCategories` (rank by type, then `Normalize(name)`, then key); `Planner.lua` `Geo.AvailableGroups` sorted by
  `CompareCategories`, its own rank removed; `UI/ListEngine.lua` colour of "event"; `Locales/frFR.lua` "Seasonal".
- [X] T027 `README.md`, `CLAUDE.md`; full check and `tools/bench_compare.sh` green.

---

## Dependencies & Execution Order

- T001 is done: the assumption FR-004 rests on holds, nothing is blocked.
- Phase 2 blocks the stories: T002 and T003, then T004, then T005.
- User Story 1: T006 and T007, then T008, then T009 to T012 (they read the new `Analyze`).
- User Story 2 after User Story 1 (same grouping): T013, T014.
- User Story 3 needs Phase 2 only, but shares `UI/Tabs.lua` and the test file with User Story 1: after it.
- Polish last: T020 and T021, T022, T023 (maintainer), T024.

## Parallel Opportunities

- T003 beside T002; T007 beside T006; T016 beside T015; T020 beside T021 (different files).

## Implementation Strategy

- MVP: Phases 1 to 3 (the Quest log and Roadbook tabs, the request itself).
- Then User Story 2 (proof and clean-up), then User Story 3 (Available tab), each ending with the full check green.
- One release for the three: between User Stories 1 and 3 a quest may still change category at its pick-up.
