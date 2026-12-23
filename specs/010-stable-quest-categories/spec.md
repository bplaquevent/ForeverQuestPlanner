# Feature Specification: Stable quest categories

**Feature Branch**: `010-stable-quest-categories`

**Created**: 2026-12-23

**Status**: Draft

**Input**: User description: "Faire en sorte de supprimer les catégories "A rendre" et "Quêtes isolées" pour que les
quêtes ne changent jamais de catégories (zone/donjon/métier/classe). Les filtres permettent déjà d'afficher les quêtes
à rendre..." (Remove the "To turn in" and "Doable single quests" categories so that quests never change category
(zone / dungeon / profession / class). The filters already show the quests to turn in.)

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A quest stays in its category while it progresses (Priority: P1)

In the Quest log tab and in the quest list of the Roadbook tab, a quest is filed by what it is: its dungeon, raid or
PvP place, its profession, its class, or its zone. Finishing its objectives no longer moves it to "To turn in": it
stays where the player last saw it, its icon and its description telling that it is ready and where to turn it in.

**Why this priority**: it is the request itself; a quest that moves when it is finished has to be searched for again.

**Independent Test**: note the category of a quest in progress, finish its objectives, and look at both tabs: the
quest is in the same category, marked as ready to turn in, and no "To turn in" category exists.

**Acceptance Scenarios**:

1. **Given** a quest in progress in a zone's category, **When** its last objective is done, **Then** it is still in
   that category, with the "to turn in" icon and the line telling whom to turn it in to.
2. **Given** a finished dungeon, raid, PvP, profession or class quest, **When** the tab is shown, **Then** it is in its
   dungeon, raid, PvP, Professions or Class category.
3. **Given** a finished quest needing a profession level the character lacks, **When** the tab is shown, **Then** its
   line still gives the level required.
4. **Given** the Quest log tab, **When** the "To turn in" filter is checked, **Then** every quest ready to turn in is
   shown, and only those, each under its own category.

---

### User Story 2 - A category does not depend on the other quests (Priority: P1)

A zone with a single quest has its own category, like any other zone. Taking, finishing, abandoning or removing
another quest never moves this one.

**Why this priority**: "Doable single quests" makes a quest move because of its neighbours, the least predictable of
the moves.

**Independent Test**: with two quests of one zone, abandon one: the other is still in the zone's category; take it
again: nothing else moved.

**Acceptance Scenarios**:

1. **Given** a zone with one quest, **When** the Quest log tab or the Roadbook tab's list is shown, **Then** the quest
   is under a category named after its zone, with the zone's level range.
2. **Given** a zone with two quests, **When** one leaves the log or the list, **Then** the other keeps its category.
3. **Given** a search or a filter keeping a single quest of a zone, **When** the list is shown, **Then** that quest is
   under its zone's category.

---

### User Story 3 - The same category in every tab (Priority: P2)

The player finds a quest under the same category in the Available tab, then in the Quest log tab once picked up, and in
the Roadbook tab.

**Why this priority**: picking a quest up is a change of state too; without this, the quest may still change category
at that moment. The first two stories are useful without it.

**Independent Test**: note the category of an available quest, add it to the Roadbook, pick it up, finish it: the
category has the same name at each stage.

**Acceptance Scenarios**:

1. **Given** an available quest to which the game and the quest database give the same zone, **When** it is picked up,
   **Then** its category in the Quest log tab is the one it had in the Available tab.
2. **Given** a class quest done in a dungeon, **When** it is shown in the Available, Quest log and Roadbook tabs,
   **Then** it is under that dungeon in all three.
3. **Given** the quest of scenario 1 in the Roadbook list, **When** it is picked up, **Then** it keeps its category in
   the Roadbook tab.
4. **Given** a quest to which the game and the quest database give different zones, **When** it is picked up, **Then**
   it moves once, to its game category, the same in the Quest log and Roadbook tabs.

---

### Edge Cases

- A quest whose objectives are in a zone and whose turn-in is in another: its category follows FR-004, whatever the
  step it has reached.
- A quest unknown to the quest database: it is filed by what the game tells of it; without any zone, under "No zone".
- A quest whose type (dungeon, raid, PvP) the game has not given yet: it may be filed by its zone until the type is
  loaded.
- A quest whose type the game does not give, unknown to the quest database and whose game category is no known
  dungeon: it is filed under its game category and no longer called a dungeon quest, in its badge and the export too.
- A quest of a world event unknown to the quest database: under its game category, as a zone.
- A quest far above the character's level: it is in its own category, and stays there when the character levels up.
- A failed quest, or one recommended for abandoning: it stays in its category, marked as today.
- A log full of quests of different zones: one category for each zone, none merged.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The Quest log tab and the quest list of the Roadbook tab MUST NOT have a "To turn in" category.
- **FR-002**: They MUST NOT have a "Doable single quests" category: a zone has its category from its first quest on.
- **FR-003**: The category of a quest MUST be the first that applies: its dungeon, raid or PvP place; Professions;
  Class; Seasonal (the quests of every world event, by QuestieDB's quest categories); its zone; "No zone".
- **FR-004**: The zone of a quest in the log MUST be its game category. The zone of a
  quest out of the log MUST be its zone in the quest database, or without one the zone of its quest giver.
- **FR-005**: The category of a quest MUST NOT depend on its progress, on the character's level, on the other quests, on
  the filters or the search, nor on where the player is. The only moves allowed: to "Turned in" (FR-010); when a
  quest enters or leaves the log, if the game and the quest database give it different zones (FR-004); when the game
  gives the type of a quest after its list is shown.
- **FR-006**: The Available, Quest log and Roadbook tabs MUST give a quest the same category, from one single rule
  (FR-003, FR-004).
- **FR-007**: A quest ready to turn in MUST show in its category what the "To turn in" category showed: whom to turn it
  in to, and the profession level it still needs.
- **FR-008**: The "To turn in" filter MUST keep showing every quest ready to turn in.
- **FR-009**: The Quest log and Roadbook tabs MUST NOT have a "Later - level too high" category: a quest above the
  character's level is in its own category, its level shown as today.
- **FR-010**: The Roadbook tab MUST keep its "Turned in" category, first in the list, as the
  only category given by a state: a quest turned in is finished.
- **FR-011**: The buttons of a category (add all, remove all), its count of quests, its level range and its folding
  MUST work as today on the categories that remain.
- **FR-013**: The categories MUST be shown in one order in the Available, Quest log and Roadbook tabs: Class, Seasonal,
  zones, dungeons, raids, PvP, Professions; in each type, alphabetically. "Turned in" stays first in the Roadbook tab.
- **FR-012**: The user documentation MUST describe the categories as they are after this change.

### Key Entities

- **Quest category**: where a quest is filed in a list: a type (dungeon, raid, PvP, profession, class, zone) and a
  name. It belongs to the quest, not to its state.
- **Game category**: the line the game's own quest log files a quest under ("Les Tarides", "Désolace"…).
- **Quest state**: to pick up, in progress, to turn in, turned in, to abandon. Shown by the icons and the description,
  selected by the filters, never by a category (except "Turned in", FR-010).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Followed from pick-up to ready to turn in, 100% of the quests of a session keep the category they had
  first, in the Quest log and Roadbook tabs.
- **SC-002**: Taking, finishing or abandoning a quest changes the category of no other quest.
- **SC-003**: At any moment, 100% of the quests shown in several tabs have the same category in each; at the pick-up, at
  least 95% of the quests keep the category they had (measured on 2026-12-23: 145 of 149 quests).
- **SC-004**: The player lists every quest ready to turn in with one click in the Quest log tab.

## Assumptions

- The "Around me" tab is out of scope: its sections (to turn in, in progress, available) say what can be done nearby;
  they are not the quest's category.
- The order of the categories (FR-013) was chosen by the maintainer on 2026-12-24, in the in-game check: it replaces "the
  most quests first", which mixed the class with the zones and moved a category when its number of quests changed.
- The Available tab still leaves out the quests of the world events.
- The Roadbook tab has no state filter, and none is added: a quest ready to turn in is told there by its icon and its
  description.
- A place whose quests have several types has one category for each type, in every tab.
- A quest keeps the same game category from its pick-up to its turn-in; checked in game by the
  maintainer on 2026-12-23.
- Nothing saved changes: categories are worked out when a list is shown.
