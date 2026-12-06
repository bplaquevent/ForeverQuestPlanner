# Feature Specification: Solver rewrite

**Feature Branch**: `004-solver-rewrite`

**Created**: 2026-12-05

**Status**: Draft

**Input**: User description: "004: the Roadbook solver rewritten, its themes as user stories (theme 1:
what the solver receives, gives and searches, with the answers to Q1–Q3), starting from the retrospective
specification 003 of version 0.1.1 and settling its known defects and open questions."

## Clarifications

### Session 2026-12-05

- Q: A quest whose required level is not reached: what does the route do? → A: The required level is a
  mandatory rule: the quest is picked up only once the level is reached along the route; when no order
  reaches it, the quest is not planned and its reason gives the level missing. No penalty remains.
- Q: "Activate nearby flight masters" may make the route longer: an accepted exception to "the fastest
  route wins"? → A: Yes, as a setting the player can turn off; the fastest route is searched with that
  obligation.
- Q: Is the 30 s limit kept now that the list is the only mode? → A: Yes, as a ceiling; the time really
  needed is measured in game.
- Q: How are the known defects and open questions of spec 003 settled? → A: One decision per item,
  recommended in this specification (Decisions), validated with it.
- Q: Questie's Forever branch stops a low quest's XP at 50 % while spec 003 goes down to 10 %: which
  fractions? → A: Forever's: 100 % up to quest level + 5, 80, 60, then 50 % from + 8.

## User Scenarios & Testing *(mandatory)*

Nothing changes for the player before User Story 9: the new solver is built and checked beside the
former one, then replaces it in one release.

### User Story 1 - One computation from facts (Priority: P1)

The list is planned by one computation that receives facts (counts, drop rates, levels, positions, the
network, settings), never a time or an XP computed elsewhere. It gives each step's times and level.
Every other part of the addon needing a travel time, a time on the spot or an XP asks it.

**Why this priority**: one source per calculation; each rule can be checked alone.

**Independent Test**: capture a problem with `/fqp dump`, run it on the bench with the game's number of
evaluations, and compare with the game's route.

**Acceptance Scenarios**:

1. **Given** an objective "10 monsters of level 12, drop 40 %, 30 s per monster", **When** the list is
   planned, **Then** the solver receives those facts and computes the time on the spot itself.
2. **Given** a route with 120 s of travel, 10 s on the spot, then a hearthstone ready in 40 s and its
   30 s cast, **When** it is read, **Then** its total is 200 s and each step gives its end time, travel,
   time on the spot, wait and level reached.
3. **Given** a service shortcut asked, **When** the NPC is chosen, **Then** its travel times are the
   Roadbook's.
4. **Given** the same facts and the same number of evaluations, **When** the solver runs twice, in game
   or on the bench, **Then** both routes are identical.

---

### User Story 2 - Mandatory rules are never broken (Priority: P1)

The route never asks for something the game refuses: a quest picked up below its required level, a
step before the steps it needs. A quest that cannot fit is reported with its reason.

**Why this priority**: a route the game refuses is useless.

**Independent Test**: plan lists mixing required levels, prerequisites, "one of" prerequisites,
exclusive quests and dungeon visits, then check every rule on the route.

**Acceptance Scenarios**:

1. **Given** a level 30 character and a quest requiring 32, the list giving enough XP before it,
   **When** planned, **Then** its pick-up comes after level 32 is reached.
2. **Given** the same quest and a list that cannot give enough XP, **When** planned, **Then** it is left
   out with "level 32 required to pick up (at most 31 reached)", and its follow-ups in the list too.
3. **Given** a quest whose two "one of" prerequisites are in the list, **When** planned, **Then** its
   pick-up comes after the turn-in of one of them, not necessarily both.
4. **Given** two quests of the list that exclude each other, **When** planned, **Then** the first in the
   list is planned and the other is left out with its reason.
5. **Given** a quest picked up and turned in inside a dungeon, with an objective outside, **When**
   planned, **Then** its turn-in comes after that objective.

---

### User Story 3 - Travel (Priority: P1)

Walks, danger, flights and lines cost what spec 003 says, with its defects corrected: every walk is
checked for danger, only the dangerous part is slowed, and an escort walks the travel model's length.

**Why this priority**: travel is most of a route's time.

**Independent Test**: compute walks through a dangerous zone in short and long pieces, and an escort.

**Acceptance Scenarios**:

1. **Given** a walk made of pieces of 200 yd, one crossing a zone 5 levels above the character, **When**
   its time is computed, **Then** that piece is checked and found dangerous.
2. **Given** a walk of two pieces of equal length, only the second dangerous, **When** its time is
   computed, **Then** it is 1.25 times the safe walk, not 1.5.
3. **Given** an escort through a pass, **When** it is timed, **Then** its length is the walk's through the
   pass, × 1.35 on straight parts as any walk.

---

### User Story 4 - Time on the spot (Priority: P1)

Objectives are read and timed as spec 003 says, with its open questions settled: the search orders every
objective, one monster set gives a loot's level, rank and rate, and the counts follow the quest's own
objectives.

**Why this priority**: with travel, it makes the route's time.

**Independent Test**: plan quests with loot from several monsters, an elite of unknown level, a
purchase, an unlocated objective among numbered ones, and a profession requirement.

**Acceptance Scenarios**:

1. **Given** a quest with a purchase between two kill objectives, **When** planned, **Then** the search
   may place the purchase anywhere between the pick-up and the turn-in.
2. **Given** an item dropped by a normal and an elite monster, **When** timed, **Then** its level, elite
   share and drop rate are weighted by the same spawn counts.
3. **Given** "Kill 8 wolves and 5 bears" with the wolves not located, **When** read, **Then** the bears
   need 5.
4. **Given** a quest whose database asks a profession level to pick it up, **When** planned, **Then** the
   "raise the profession" step comes before the pick-up.

---

### User Story 5 - XP and levels (Priority: P2)

Levels along the route and the XP shown agree: the rested bonus counts for both, and a dungeon visit
gives each member its own kind of XP.

**Why this priority**: levels decide the required-level rule (User Story 2).

**Independent Test**: plan a route with rested XP and a dungeon visit holding a kill objective.

**Acceptance Scenarios**:

1. **Given** 1000 rested XP and a kill objective giving 600 XP, **When** shown, **Then** the step shows
   1200 XP and the level counts 1200.
2. **Given** a dungeon visit with a kill objective and a turn-in, **When** its XP is computed, **Then** the
   kills get the rested bonus and the turn-in does not.
3. **Given** a quest of level 20 with 1000 base XP and a character of level 30, **When** its XP is
   computed, **Then** it gives 500.

---

### User Story 6 - Teleports, binds and flight masters (Priority: P2)

Teleports, binds and flight masters work as spec 003 says. The nearby flight masters, when the setting
is on, are an accepted exception to the fastest route, inside the time limit.

**Why this priority**: they shorten routes but are not needed for a correct one.

**Independent Test**: plan a case with an unknown flight master within 500 yd, the setting on then off.

**Acceptance Scenarios**:

1. **Given** the setting on and an unknown flight master within 500 yd of a step, **When** planned,
   **Then** it is in the route, even when the route gets longer, and the computation still ends within
   30 s.
2. **Given** the setting off, **When** planned, **Then** no flight master is added that lengthens the
   route.

---

### User Story 7 - Steps on the spot first, services, skipped transport (Priority: P2)

These keep spec 003's behaviour; the solver no longer changes saved data.

**Why this priority**: kept behaviour, checked by spec 003's checks.

**Independent Test**: the checks of T038 and spec 003's checks of FR-006, FR-010, FR-026 and FR-041,
repointed at the new solver, pass.

**Acceptance Scenarios**:

1. **Given** every pick-up place of a quest marked "Not here", **When** the list is planned, **Then** every
   place is used, as today, and the computation itself writes nothing to the saved data.

---

### User Story 8 - The best route within 30 s (Priority: P1)

The search finds the shortest route that breaks no mandatory rule, within 30 s in game, while the player
keeps playing; stopped by the limit, it gives the best route found.

**Why this priority**: the Roadbook must be good and arrive in time.

**Independent Test**: on small generated lists, compare with every order the rules allow; on saved cases,
compare with the former solver; in game, time a list of 20 quests.

**Acceptance Scenarios**:

1. **Given** a list of at most 3 quests, **When** planned, **Then** the route's time equals the best of
   every order the rules allow.
2. **Given** a large list, **When** 30 s have elapsed, **Then** the computation ends, final flight-master
   pass included, with a route breaking no mandatory rule.
3. **Given** two routes of 50 min with 9 000 XP and 52 min with 12 000 XP, **When** compared, **Then** the
   first wins.

---

### User Story 9 - The switch (Priority: P1)

The new solver plans the Roadbook; the former one and the game part's computations of times, XP and
spots are removed. Saved lists and Roadbooks are kept.

**Why this priority**: until then, the player gets nothing of this feature.

**Independent Test**: on a character with a saved list and Roadbook of 0.1.1, load the new version,
follow and recompute the Roadbook.

**Acceptance Scenarios**:

1. **Given** a list and a Roadbook saved by 0.1.1, **When** the new version loads, **Then** both are
   there and the Roadbook can be followed and computed again.
2. **Given** the new version, **When** `/fqp dump` captures a problem, **Then** the bench computes the
   game's route from it.

---

### Edge Cases

- A quest whose required level is not reached even with every other quest done before it: left out
  with the level missing (FR-006); its follow-ups in the list are left out too (FR-007).
- Order rules that cannot all be met: a rule closing a cycle is dropped with a warning (spec 003
  FR-039); a step the search still cannot place leaves its quest out with a reason (FR-010), never
  silently.
- The limit is reached before the first complete route: the construction's route, which breaks no
  mandatory rule, is given (FR-005).
- An elite monster of unknown level: timed as an elite, giving 0 XP (FR-019).
- Quests' drop data answering nothing for a monster: the database's rates are read (FR-020).

## Requirements *(mandatory)*

### Functional Requirements

#### Kept behaviour

- **FR-001**: The new solver MUST meet every requirement of spec 003 (FR-001 to FR-050, values and
  settings included) that this specification does not change. A changed requirement of spec 003 is
  named in the requirement that changes it and in Decisions.

#### What the solver receives and gives (theme 1)

- **FR-002**: The solver MUST receive facts and settings only: positions, spawn points, counts, drop
  rates, monster levels and ranks, quest levels, base XP and the game's XP figures, required levels,
  the network known, the bind point, the teleports and their state, the settings. No travel time, time
  on the spot, XP, level or hunting spot MUST be computed before it.
- **FR-003**: Every other part of the addon needing a travel time, a time on the spot, an XP or a level
  reached MUST get it from the solver: the service NPC chosen (spec 003 FR-010), the XP shown in the
  tabs and quest descriptions, and the level check when a chain is added to the list.
- **FR-004**: For each step the route MUST give its end time, travel time, time on the spot, wait and
  level reached. The total time MUST be the sum of the travel, time on the spot and waits of its steps.
- **FR-005**: The best route MUST be the one with the shortest total time among the routes that break no
  mandatory rule (spec 003 FR-035 to FR-039, FR-006 below), the nearby flight masters excepted (FR-024).
  XP counts only through the levels it brings. Its value holds no penalty. Stopped by its limit, the
  search MUST give the best route found, which breaks no mandatory rule. (Changes spec 003 FR-046.)

#### Mandatory rules (themes 1 and 5)

- **FR-006**: A pick-up MUST come only once the level reached before it is at least the quest's required
  level, inside a dungeon visit too. A quest whose required level is not reached even when every other
  quest of the list comes before it MUST be left out with "level <n> required to pick up (at most <m>
  reached)". No level penalty or level warning remains. (Changes spec 003 FR-040, FR-046; settles
  KD-002, OQ-008.)
- **FR-007**: A quest whose prerequisite in the list is left out MUST be left out too, with "needs
  <title>".
- **FR-008**: When several "one of" prerequisites of a quest are in the list, its pick-ups MUST come
  after the turn-in of at least one of them. (Changes spec 003 FR-038; settles OQ-012.)
- **FR-009**: Of quests of the list that exclude each other, the first in the list's order MUST be
  planned and the others left out with "excluded by <title>". (Settles OQ-010.)
- **FR-010**: The order of a quest's own steps (spec 003 FR-035) MUST hold inside dungeon visits too: a
  quest picked up in a visit, with objectives outside, is turned in at a later visit or outside, after
  them. A step the search cannot place MUST leave its quest out with "order rules cannot be met".
  (Changes spec 003 FR-035, FR-047; settles OQ-013, OQ-014.)

#### Travel (theme 3)

- **FR-011**: Danger MUST be checked on every straight piece of a walk, whatever its length, at its start
  and at 25, 50, 75 and 100 % of it. (Changes spec 003 FR-022; settles KD-001.)
- **FR-012**: The 1.5 factor MUST apply to the pieces found dangerous only. (Changes spec 003 FR-022;
  settles OQ-001.)
- **FR-013**: An escort's length d MUST be the walk length of spec 003 FR-020 (× 1.35, passes), without
  the network. (Changes spec 003 FR-029; settles KD-003.)
- **FR-014**: Each objective's point and hunting spot MUST be chosen by the route's travel time, never
  by a straight distance. (Changes spec 003 FR-018; settles OQ-016.)

#### Time on the spot (theme 4)

- **FR-015**: The search MUST be free to order every objective of a quest, purchases included, between
  its pick-up and its turn-in, under two rules only: a source item before the objectives that need it,
  and an escort bound to its pick-up (spec 003 FR-037). (Changes spec 003 FR-018, FR-036; settles
  OQ-002, OQ-003.)
- **FR-016**: A loot objective's level, elite share and drop rate MUST come from the same monsters,
  weighted by the same spawn counts; its time per monster and its XP follow. (Changes spec 003 FR-015,
  FR-016; settles OQ-005.)
- **FR-017**: The i-th number of the objectives text MUST go to the i-th objective of the database's
  list, located or not; a talk or place objective counts 1. (Changes spec 003 FR-013; settles OQ-017.)
- **FR-018**: An item objective MUST be "loot" only when a monster dropping it has a located point;
  otherwise "use an object" when an object holding it is located, else "buy". (Changes spec 003 FR-012;
  settles OQ-018.)
- **FR-019**: A monster's rank MUST be read even when its level is unknown: an elite of unknown level is
  timed as an elite and gives 0 XP. (Changes spec 003 FR-015; settles OQ-019.)
- **FR-020**: When Questie's drop data gives no rate for a monster, the database's rates MUST be read as
  in spec 003 FR-016 step 2. (Changes spec 003 FR-016; settles OQ-020.)
- **FR-021**: An escort with several pick-up places MUST be bound right after the last of them and timed
  as an escort with one place. (Changes spec 003 FR-029, FR-037; settles OQ-021 in part.)
- **FR-022**: A profession level given by the database MUST be a pick-up requirement: its "raise the
  profession" step comes before the pick-up. A level read in an objective of the log stays a turn-in
  requirement. (Changes spec 003 FR-019; settles OQ-024.)

#### XP and levels (theme 2)

- **FR-023**: The XP shown MUST include the rested bonus each step gets, as the levels do. In a dungeon
  visit, monster XP MUST get the rested bonus as any objective, quest XP not; all at the level of entry.
  (Changes spec 003 FR-034, FR-049; settles OQ-004, OQ-006.)
- **FR-030**: A quest MUST give, at level L, its base XP × 100 % up to quest level + 5, 80 % at + 6,
  60 % at + 7, 50 % from + 8 (Forever's own fractions), rounded as in spec 003 FR-032. (Changes spec 003
  FR-032.)

#### Teleports, binds, flight masters (theme 6)

- **FR-024**: The nearby flight masters (spec 003 FR-045), when their setting is on, MUST be the only
  accepted exception to the fastest route: the shortest route is searched with them. Their final pass
  MUST end within the computation's limit (FR-026). (Changes spec 003 FR-045, FR-047; settles OQ-007.)

#### Steps on the spot first, services, skipped transport (theme 7)

- **FR-025**: The solver MUST NOT change saved data. The "Not here" marks, when they cover every place,
  are erased by the game part before the computation, with spec 003 FR-006's result. (Settles OQ-022.)

#### Search (theme 8)

- **FR-026**: The computation MUST end within 30 s of elapsed time in game after preparation, every part
  of the search checking the limit, the final flight-master pass included; the limit of 40 000
  evaluations stays. The construction always completes; the limit is checked from the improvements on.
  (Changes spec 003 FR-047, FR-048; settles OQ-015.)

#### The switch

- **FR-027**: Once the new solver plans the Roadbook, the former solver and the game part's
  computations of times, XP and hunting spots MUST be removed: one solver in the game.
- **FR-028**: `/fqp dump` MUST capture the facts the solver receives, so that the bench computes the
  game's route from them with the same number of evaluations.
- **FR-029**: Lists and Roadbooks saved by 0.1.1 MUST be kept; a change of their structure comes with
  its migration step.

### Decisions

| Item of spec 003 | Decision | Requirement |
|---|---|---|
| KD-001 short pieces not checked for danger | Every piece checked | FR-011 |
| KD-002 dungeon pick-up not level-checked | Required level mandatory there too | FR-006 |
| KD-003 escort in straight distance | Walk length of the travel model | FR-013 |
| OQ-001 whole walk × 1.5 | Dangerous pieces only | FR-012 |
| OQ-002 fixed objectives in preparation order | Ordered by the search | FR-015 |
| OQ-003 purchase fixed | Free like the others | FR-015 |
| OQ-004 dungeon monster XP as quest XP | Each member its own kind; rested on monsters | FR-023 |
| OQ-005 loot level from first monster | Same monsters, same weights | FR-016 |
| OQ-006 totals without rested XP | Rested XP shown | FR-023 |
| OQ-007 final pass outside the limit | Inside the limit; exception kept (Q2) | FR-024, FR-026 |
| OQ-008 3600 s per early pick-up place | No penalty: mandatory rule (Q1) | FR-006 |
| OQ-009 teleport before the service | Kept: a teleport is travel, the service stays the first action | FR-001 |
| OQ-010 exclusive quests not checked | First in the list planned, others left out | FR-009 |
| OQ-011 quest started by an item alone | Kept: not planned, "quest giver not located"; settled when such a quest is met | FR-001 |
| OQ-012 every "one of" prerequisite | One suffices | FR-008 |
| OQ-013 objectives after a turn-in in a visit | Quest order holds in visits | FR-010 |
| OQ-014 step silently left out | Quest left out with a reason | FR-010 |
| OQ-015 limit exceeded by inner loops | Every part checks the limit | FR-026 |
| OQ-016 straight-line objective order | Travel time | FR-014 |
| OQ-017 numbers shifted by unlocated objectives | Database's objective order | FR-017 |
| OQ-018 loot with only object points | Loot needs a located monster | FR-018 |
| OQ-019 elite of unknown level timed as normal | Timed as an elite | FR-019 |
| OQ-020 empty drop data final | Database's rates read | FR-020 |
| OQ-021 escorts not bound | Several places: bound after the last; quest in the log: kept as is | FR-021 |
| OQ-022 marks erased during a computation | The solver writes nothing | FR-025 |
| OQ-023 temporary speed observed | Out of scope: learning speeds has its own specification | — |
| OQ-024 database profession level at turn-in | A pick-up requirement | FR-022 |
| OQ-025 quest without level keeps its XP | Kept: no fact to scale it | FR-001 |
| FR-032 Classic fractions down to 10 % | Forever's: 50 % from + 8 | FR-030 |

### Key Entities

- **Facts**: what the solver receives (FR-002); captured by `/fqp dump` for the bench.
- **Route**: the steps with their end time, travel, time on the spot, wait and level (FR-004).
- **Mandatory rule**: an order rule or the required level; never broken by a route given.
- **Left-out quest**: a quest of the list not planned, with its reason.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every requirement of this specification, and every requirement of spec 003 it keeps, has an
  automated check citing its identifier, passing with the new solver.
- **SC-002**: The expected values of spec 003's checks change only for the requirements named in
  Decisions; the other checks change only how they call the solver.
- **SC-003**: On 100 generated lists of at most 3 quests (fixed seed), the route's total time equals the
  best of every order the rules allow.
- **SC-004**: On every saved case captured in game, the new route breaks no mandatory rule, and its
  total time is at most 2 % above the former solver's route order evaluated by the new solver.
- **SC-005**: In game, a list of 20 quests is computed within 30 s while the game stays playable.
- **SC-006**: The number of routes evaluated in 30 s in game is measured on a saved case and recorded.
- **SC-007**: No travel time, time on the spot or XP is computed outside the solver, and the former
  solver is gone.
- **SC-008**: A list and a Roadbook saved by 0.1.1 are there after the switch and can be followed.

## Assumptions

- Scope: list mode only. The automatic choice of quests and the duration and level goals stay out; the
  maintainer's verdicts P-01, P-02, P-06 and P-07 (spec 003, Assumptions) wait for them.
- Out of scope: putting quests into the list, the learning of passes and speeds (OQ-023), and the
  tracking of the Roadbook, except what spec 003 states.
- Values (times, factors, bounds, limits) and settings are spec 003's unless changed here.
- Spec 003 keeps describing version 0.1.1: a kept rule is written there, a changed one here.
- When QuestieDB exposes an XP computation, it is called rather than copied (constitution,
  Dependencies); checked when planning.
- The saved bench cases of `tools/cases/` hold values computed by the game part: new captures made in
  game by the maintainer replace them (FR-028).
- Nothing reaches the player before the switch (User Story 9), released as one version.
- The rules of `docs/solver/01-contrat.md` are in this specification; that file is deleted once it is
  committed, with the maintainer's agreement.
