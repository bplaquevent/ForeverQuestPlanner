# Feature Specification: Roadbook computation

**Feature Branch**: `003-roadbook-computation`

**Created**: 2026-12-04

**Status**: Draft

**Input**: User description: "Retrospective specification of the Roadbook computation, derived from the
code of version 0.1.1: what the addon computes when it plans the player's list of quests (steps,
travel, time on the spot, XP and levels, order rules, teleports, search for the fastest route), with
the known defects and the open questions, replacing the former inventory of the solver's rules."

## Clarifications

### Session 2026-12-04

- Q: Do the behaviours under an open question or a known defect also get an automated check of their
  current behaviour? → A: Yes: every requirement gets a check; those under an open question or a known
  defect are labelled with its identifier (OQ-xxx, KD-xxx), to be changed on purpose when it is settled.
- Q: Is putting quests into the list (prerequisites added, "Add the chain" and its level check) part of
  this specification? → A: No: out of scope, to be described by its own retrospective specification.
- Q: When are the open questions OQ-006 to OQ-024 settled? → A: At the solver rewrite; they stay open
  here, and the maintainer's validation of this specification counts as their examination (SC-001).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The route does every quest of the list (Priority: P1)

The player puts quests in the Roadbook list. The Roadbook is the fastest route found that does
everything left to do for each of them, each action once. A quest that cannot be planned is reported
with its reason, and the others are still planned.

**Why this priority**: this is what the Roadbook is for.

**Independent Test**: plan a list with a quest in the log (3 of 10 monsters killed), a quest not
picked up, and a quest whose turn-in NPC is unknown, then read the steps.

**Acceptance Scenarios**:

1. **Given** a quest in the log with 3 of 10 monsters killed, **When** the list is planned, **Then**
   the route has "kill 7" then "turn in", and no pick-up.
2. **Given** a quest whose giver is a single NPC whose spawns form 3 places, **When** the list is
   planned, **Then** the route has one pick-up step per place, all before the rest of the quest.
3. **Given** a quest whose turn-in NPC is not located, **When** the list is planned, **Then** it is
   left out with "turn-in NPC not located", and the other quests are planned.
4. **Given** a service shortcut asked with an empty list, **When** it is planned, **Then** the route
   has the service step first (a flight master within 500 yd may follow it).

---

### User Story 2 - Travel takes a realistic time (Priority: P1)

Each leg between two steps costs the fastest way the character can use: walking, known flight paths,
boats and zeppelins of the character's faction, and the hearthstone or class teleports when they save
time.

**Why this priority**: travel is most of a route's time.

**Independent Test**: compute the legs between points in one zone, in two zones linked by a pass,
across a sea, and through a zone too high for the character.

**Acceptance Scenarios**:

1. **Given** two points 700 yd apart in the same zone and a speed of 7 yd/s, **When** the leg is
   computed, **Then** it takes 700 × 1.35 / 7 = 135 s.
2. **Given** the same walk whose end lies in a zone whose minimum level is 3 above the character's,
   **When** the leg is computed, **Then** it takes 135 × 1.5 = 202.5 s.
3. **Given** two known flight points 3000 yd apart on the network, **When** the flight is the fastest
   way, **Then** it takes 3000 / 30 + 30 = 130 s, plus the walks to and from the flight points.
4. **Given** a hearthstone ready whose bind point is 100 s from the next step, while the leg would take
   400 s, **When** the route is computed, **Then** the hearthstone is used: 30 s cast + 100 s,
   saving 270 s (at least 120 s are required).

---

### User Story 3 - Time on the spot follows the objective (Priority: P1)

Each step costs the time its objective needs: talking, killing, looting at the best hunting spot,
escorting, raising a profession, a dungeon visit, a service.

**Why this priority**: with travel, it makes up the route's duration and the order chosen.

**Independent Test**: compute the steps of quests with each kind of objective, default settings.

**Acceptance Scenarios**:

1. **Given** "kill 10 monsters" at a spot of 20 spawn points, **When** the step is computed,
   **Then** it takes 10 × 30 × 0.75 = 225 s.
2. **Given** "loot 5 items" with a 40 % drop rate at a spot of 20 points, **When** the step is
   computed, **Then** it takes 5 × 2.5 × 30 × 0.75 = 281.25 s (12.5 kills, fewer than the 20 points,
   so no 1.3 factor).
3. **Given** quests inside a dungeon, **When** the list is planned, **Then** they are done in one visit
   that takes the dungeon time (60 min by default), whatever its content.

---

### User Story 4 - XP and levels along the route (Priority: P2)

The route tells the level reached at each step and the XP of each step, at the level the character
has when doing it.

**Why this priority**: the level reached allows the pick-ups of higher quests and changes the XP.

**Independent Test**: plan a route that crosses a level and read the XP of the steps before and after.

**Acceptance Scenarios**:

1. **Given** a level 10 character, **When** monsters of level 10, 14 and 7 are killed, **Then** each
   gives 95, 114 and 54 XP.
2. **Given** a quest 6 levels below the character, **When** it is turned in, **Then** it gives 80 % of
   its XP, rounded to the nearest 5, 10, 25 or 50 depending on the amount.

---

### User Story 5 - The order respects the rules of the quests (Priority: P1)

The route never turns a quest in before its objectives, picks up a follow-up before its prerequisite
is turned in, or breaks an escort. Within these rules, the objectives that can be done in any order
are ordered to save time.

**Why this priority**: a route that breaks these rules cannot be followed.

**Independent Test**: plan a list with a chain of two quests, an escort and a quest with free
objectives, then check every rule on the route.

**Acceptance Scenarios**:

1. **Given** quest B whose prerequisite A is in the list, **When** the list is planned, **Then** A is
   turned in before B is picked up.
2. **Given** an escort quest to pick up at a single place, **When** the list is planned, **Then** the
   escort comes right after its pick-up, with nothing in between.
3. **Given** order rules that contradict each other, **When** the list is planned, **Then** one rule is
   dropped and the quest gets an order warning.
4. **Given** a quest picked up below its required level, **When** no better order exists, **Then**
   the route keeps it, and the quest gets a level warning.

---

### User Story 6 - The fastest route is searched within a limit (Priority: P2)

The computation searches for the route with the shortest total time, within a limit of time and of
routes tried, and gives the same route for the same facts and the same number of routes tried.

**Why this priority**: it makes the result both good and repeatable (bench, tests).

**Independent Test**: run the bench twice on a saved case with the same evaluation budget and compare
the routes.

**Acceptance Scenarios**:

1. **Given** one problem and a budget of N evaluations, **When** the search runs twice, **Then** both
   routes are identical.
2. **Given** two routes of 50 min with 9 000 XP and 52 min with 12 000 XP, **When** they are compared,
   **Then** the first one wins: XP does not count.

---

### Edge Cases

- The position is unknown (in an instance, no map): nothing is computed, see FR-001.
- Two points with no way between them (other continent, no network path): the leg costs a flat 480 s.
- The bind point is unknown: the hearthstone has no destination unless the route binds at an inn first.
- The faction is unknown: no flight point is usable.
- At the maximum level, every step gives 0 XP; levels beyond the XP table are never reached.
- Construction cannot place a step (its rules cannot be met): the step is silently left out of the
  route.

## Requirements *(mandatory)*

### Functional Requirements

#### Starting a computation

- **FR-001**: A computation MUST need the player's position. Without it, it MUST fail with "Unknown
  position (in an instance or map unavailable)" and be computed again once the position is known.
- **FR-002**: With an empty list and no service shortcut, nothing MUST be computed. The quests already
  turned in MUST be removed from the list first. When no quest of the list can be planned and there is
  no service, the computation MUST fail with "No quest of the list can be located."
- **FR-003**: The quest log read by the computation MUST be captured just before it starts.
- **FR-004**: The computation MUST run in slices of about 15 ms per frame. While it runs, another
  computation MUST be refused with "Computing the Roadbook (up to 30 s), please wait…", and the list
  cannot be changed.

#### What the route contains

- **FR-005**: The route MUST contain, for each quest of the list, the actions left to do, each once:
  - the pick-up, when the quest is not in the log;
  - the objectives not yet done, with the count still needed;
  - a "raise the profession" step when needed (FR-019);
  - the turn-in, always last of the quest's own steps.
- **FR-006**: Pick-up places:
  - A quest given by exactly one NPC (no object, no item) whose spawns form at least 2 places MUST get
    one pick-up step per place, at most 5, the nearest to the player first. A spawn joins a place when
    it is within 150 yd on each axis of the place's first spawn; all spawns outside dungeons are used.
  - Places the player marked "Not here" MUST be left out. When all are marked, the marks are erased
    and every place comes back.
  - Otherwise there is one pick-up at the giver's place nearest the player.
- **FR-007**: Quest givers and turn-in NPCs MUST be located from their NPCs, then their objects. A
  quest started by an item and an NPC or object MUST be picked up where the item drops (the NPCs and
  objects when it drops nowhere located). A quest started by an item alone has no pick-up place. The
  turn-in is at the turn-in NPC's point nearest the quest's previous step.
- **FR-008**: A quest that cannot be planned MUST be left out with its reason, under the list's title
  of the quest, while the others are planned. The reasons are:
  - "turn-in NPC not located";
  - "failed: abandon it and pick it up again";
  - "an objective is not located", for a quest in the log with nothing left at a known place;
  - "quest giver not located";
  - "<profession> <level> required to turn in (you: <level>)", for a complete quest;
  - the text of an internal error.

  A quest in the log with an objective not located while others remain, and a quest to pick up with an
  objective not located, MUST be planned with the warning "an objective is not located".
- **FR-009**: The steps inside a dungeon MUST be grouped into one visit per dungeon, placed at the first
  member's point (the dungeon's entrance). A further visit of the same dungeon is made for a quest whose
  prerequisite has steps in that dungeon and is turned in outside it (at most 20 levels deep).
- **FR-010**: A service shortcut MUST be a 60 s step at the chosen NPC, first in the route, and it can
  be planned with an empty list. The NPC is chosen when the shortcut is asked: among the 12 nearest on
  the player's continent (8 near each other continent's flight master when there are none), the one
  with the shortest travel.

#### Objectives of a quest

- **FR-011**: The objectives of a quest MUST be read from the quest database, in this order: monsters
  (or "talk" for a speech icon), objects, items, kill credits, the "reach a place" objective, then the
  source items the quest gives. Reputation and spell objectives count as not located.
- **FR-012**: An item objective MUST be:
  - "loot" when monsters drop it (points: the monsters', then the objects');
  - "use an object" when only objects hold it;
  - "buy" from vendors not hostile to the character, outside dungeons, when no drop is located.
  At most 6 monsters and 6 objects are used: when there are more, those of the quest's zone first, then
  the monsters nearest the quest's level.
- **FR-013**: The count needed MUST be taken in this order:
  1. for a quest in the log, the count left (needed − done), 0 when done;
  2. for a quest to pick up, the game's count;
  3. the i-th number from 2 to 50 in the objectives text, for the i-th objective located;
  4. 6 for kill or loot, 1 otherwise.

  A source item counts 1, or 0 when it is in the bags. An objective at 0 is left out. A hidden "talk"
  objective of a quest in the log (talk not matching any listed objective) counts only once every listed
  objective is done. A source item is left out once no remaining objective needs it.
- **FR-014**: Positions MUST be sampled per zone: one spawn every max(1, ⌊n / 10⌋), so 10 to 19 points
  for a zone of 10 or more spawns. A spawn inside a dungeon becomes the dungeon's entrance (the map's
  entrance within 400 yd when there is one) and ends that zone's sampling. The points of a "reach a
  place" objective are all used.
- **FR-015**: A monster's level MUST be the rounded mean of its minimum and maximum levels. It is elite
  when its rank is 1, 2 or 3, known only when its level is known. A loot objective takes the level and
  rank of its first monster.
- **FR-016**: An item's drop rate MUST be the mean of its monsters' rates weighted by their spawn counts,
  among the monsters with a known rate and a sampled point. Each rate is read:
  1. from Questie's loaded drop data when it is available (its answer, even empty, is final);
  2. otherwise the correction when it is ≥ 0, Wowhead's when the correction says so, else the
     private-server value, else Wowhead's.
- **FR-017**: An escort MUST be recognised by words of the quest's text ("escort", "help … escape";
  with the database's escort flag also "protect", "defend", "safely", "to safety", "must reach", "keep …
  safe", "show … the way", "help … to the road", "help … get", "go with"). Its "reach a place" objective
  is the escort.
- **FR-018**: The objectives MUST be ordered at preparation, from the pick-up point (or the player):
  - each time the nearest objective in a straight line, the first one on a tie;
  - while a source item is to get, the objectives that need it wait (talk, object, place, buy);
  - for an escort to pick up, the escort first.

  For each objective, its point is the best hunting spot (FR-024) or its point nearest the previous one.
- **FR-019**: A quest whose turn-in needs a profession level the character lacks MUST get a step "raise
  the profession" before the turn-in, when the character's professions are known. The level needed is
  the database's, or a level read near the profession's name in an objective of the log. The step is at
  the nearest trainer of the profession on the same continent (NPCs friendly to the character), or at
  the previous step's point without a map pin.

#### Travel

- **FR-020**: A walk between two points of the same continent MUST cost length / speed. Walking between
  continents is impossible.
  - Length: the straight distance × 1.35.
  - When the points are at least 200 yd apart, in two different zones, and passes join the zones: the
    shortest way through the passes × 1.2, even when longer than the straight line. Two passes are
    joined when they border the same zone.
- **FR-021**: The speed MUST be the greater of 7 yd/s and the last mounted speed observed, the same over
  the whole route.
- **FR-022**: Danger MUST be checked on each straight piece of a walk longer than 300 yd: the minimum
  zone level is read at 25, 50, 75 and 100 % of the piece. If the highest exceeds the character's level
  before the step by more than 2, the whole walk takes 1.5 times as long.
- **FR-023**: The network MUST be made of:
  - the flight points known and usable by the character (faction, class); a flight goes through known
    points only and costs length / 30 + 30 s;
  - the docks of the boat, zeppelin and airship lines of the character's faction or neutral; ends within
    60 yd on each axis are one dock; a line costs 180 s, one way as described. A line's faction is the
    map's, else the supplement's, else its kind's (zeppelin: Horde, boat: Alliance, airship: neutral),
    else neutral.

  Walks, flights and lines combine freely.
- **FR-024**: Hunting spots MUST be built from the monster's spawns outside dungeons (at most 400 per monster,
  over all its zones). A spawn joins the nearest group whose centre is within 100 yd; a group of at least 3 is
  a spot, placed at its spawn nearest the centre. The initial spot minimises the travel from the previous
  point (flight points known now) plus the killing time. The search may switch to one of the 8 most populated
  spots, ignoring those within 30 yd of the initial one; none for an escort.
- **FR-025**: A leg MUST cost the cheaper of the direct walk and a walk to one of the 3 network points
  nearest the start, the network, then a walk from one of the 3 nearest the arrival. With no way at all
  it costs a flat 480 s. Every step has a position; a profession step without a trainer takes the
  previous step's point.
- **FR-026**: A transport the player skipped MUST be banned on the first travelled leg of the next
  computation only: for a flight, every flight leaving a flight point within 200 yd of the skipped start;
  for a line, the line whose two docks are within 200 yd of the skipped points.

#### Time on the spot

- **FR-027**: Fixed times MUST be: a pick-up, a turn-in and a flight master's activation 10 s; binding
  at an inn 20 s; a dungeon visit the dungeon time setting (60 min, 15–180); a service 60 s.
- **FR-028**: An objective MUST cost count × time per unit:
  - kill: the time per monster, 30 s (10–90), or 75 s for an elite (20–240);
  - loot: monsters per item × time per monster, with monsters per item = 100 / max(rate %, 1), or the
    setting (2, 1–20) when the rate is unknown or 0;
  - use an object: 20 s; talk, place, buy: 10 s.

  At a spot, kill and loot are multiplied by its factor: n ≥ 15 points → 0.75; 8–14 → 1; 4–7 → 1.25;
  3 → 1.6; × 1.3 when more kills are needed than n.
- **FR-029**: An escort MUST cost max(0, d / 2.5 − d / speed) + 90 s, d being the straight distance from
  the previous step's point (0 on another continent). An escort to pick up at a single place with no
  objective step and no profession step is timed on its turn-in, added to its 10 s.
- **FR-030**: Raising a profession MUST cost max(1, missing points) × time per point (20 s, 5–120).

#### XP and levels

- **FR-031**: A monster MUST give the Classic XP at character level N:
  - gray level: N ≤ 5 → 0; 6–39 → N − ⌊N/10⌋ − 5; 40+ → N − ⌊N/5⌋ − 1; a monster at or below it, or of
    unknown level, gives 0;
  - base N × 5 + 45; higher monster: × (1 + 0.05 × min(gap, 4)); lower monster: × (1 − gap / ZD), with ZD
    5 for N ≤ 7, 6 ≤ 9, 7 ≤ 11, 8 ≤ 15, 9 ≤ 19, 11 ≤ 29, 12 ≤ 39, 13 ≤ 44, 14 ≤ 49, 15 ≤ 54, 16 ≤ 59,
    17 beyond; elite × 2; rounded down, never negative.

  An objective gives kills × that XP; monsters killed on the way do not count.
- **FR-032**: A quest MUST give, at level L: the Classic quest XP of its level and base, 100 % up to
  quest level + 5, then 80, 60, 40, 20 %, 10 % from + 10, rounded to 5 (up to 100), 10 (500), 25
  (1000), 50 beyond. For a quest in the log, the game's figure scaled by the ratio of the formula at L
  to the formula at the current level. When the formula gives 0 at the current level (no quest level or
  base XP), the game's figure is kept at every level; a quest without a level keeps its step's XP. 0 at
  the maximum level.
- **FR-033**: The XP of the current level MUST be the game's; the next levels use the Classic table
  scaled by the ratio of the game's value to the table's at the current level. The XP beyond a level carries
  over to the next. No level-up beyond the table.
- **FR-034**: Each step's XP MUST be computed at the level reached before it. The rested XP doubles
  objective XP while it lasts (min(rested left, the step's XP)); the XP totals shown leave it out, the
  levels include it. A dungeon visit gives the sum of its members at the level of entry, counted as
  quest XP.

#### Order rules

- **FR-035**: Within a quest, every pick-up place MUST come before every other step of the quest, and
  the turn-in after every other step, except inside a dungeon visit that holds both.
- **FR-036**: Free objectives (kill, loot, use an object; not an escort, not waiting for a source item)
  MAY be reordered among themselves. Any other objective MUST keep its place in the order of FR-018
  relative to the groups of free objectives around it.
- **FR-037**: An escort MUST come right after its single pick-up place, with nothing in between, when it
  is the quest's first objective; an escort timed on the turn-in is bound the same way. The binding is
  dropped when the step before is a dungeon visit.
- **FR-038**: Each prerequisite of a quest to pick up that is planned in the list MUST be turned in
  before every pick-up place of the quest. Every prerequisite counts, the alternatives "one of" too. A
  follow-up already in the log gets no such rule.
- **FR-039**: A rule that would close a cycle MUST be dropped, the earlier rules kept, and the quest
  MUST get an order warning.
- **FR-040**: A pick-up below the quest's required level MUST be allowed, at a cost of 3600 s per
  pick-up step in the route's value, and the quest gets a level warning. The level is checked before the
  step's travel. The required level is recorded only when above the character's level.
- **FR-041**: Steps on the spot first: while the Roadbook is followed, every 3 s, when the player is not
  busy (flying, in combat, dead) and no service is pending:
  - candidates are the pick-ups, objectives, profession steps, turn-ins and dungeon visits not done
    within 150 yd, or anywhere in the player's capital, whose level fits (pick-up: required level;
    objective: quest level ≤ character level + 2, or − 2 for an elite quest, never with elite quests
    turned off; turn-in and profession: always), and whose order rules allow them;
  - when one not seen before comes after a step outside the city, the Roadbook is computed again with
    those candidates before every step outside the city that has a position.
  - *Amended by spec 005 (adaptive following): this rule is replaced by a check of the time left of the saved order
    against the best order found from the player's position; its radius, level limit and capital rule are gone.*

#### Teleports, binds, flight masters

- **FR-042**: Teleports MUST be used under these rules.
  - Sources: the hearthstone (in the bags, not turned off; cast 30 s, cooldown 3600 s) and the known
    class teleports with a destination (one setting turns them all off; spells using runes share their
    charges, a spell without runes left is not offered).
  - A teleport may replace a leg when it saves at least 120 s, never before a step bound to the previous
    one. The biggest gains are taken first, one per leg, if ready at the departure, with charges left,
    and with two uses of the same spell at least cooldown + cast apart, on the times of the route
    without teleports.
  - The teleports that turn out impossible are removed, 4 passes at most; a route still holding one is
    worse than any route without. A teleport not ready when used adds its wait to the route's time.
- **FR-043**: The bind point MUST be the saved one when it matches the game's bind name, else guessed:
  a starting area of that name, the only innkeeper of that place, the centre of its innkeepers, or the
  zone's centre. A teleport's arrival is the observed one, else the spell's known destination.
- **FR-044**: Binding at an inn (friendly innkeepers, outside dungeons) MUST be tried only when a
  teleport to the bind point exists, right after a step or the start within 500 yd of the inn. Inns within 60 yd of
  the current bind point are ignored. Later hearthstones go to the new bind point.
- **FR-045**: Flight masters not known yet (one per usable flight point: the database's flight master
  within 150 yd, else the flight point) MUST be handled as follows; one setting turns both off:
  - within 2500 yd of a step or the start: tried right after the nearest one during the search;
  - within 500 yd of a step or the start: in a final pass, inserted where it costs least, kept even if the route gets
    longer.

  An activated flight master is usable from the next leg.

#### Search for the fastest route

- **FR-046**: The value of a route MUST be its total time plus 3600 s per pick-up below its required
  level. XP MUST NOT count. A change is kept only when it lowers the value by more than 10⁻⁶.
- **FR-047**: The search MUST run, in order:
  1. **construction**: steps inserted one by one at the cheapest place, the detour estimated with the
     starting network and level, travel only; nothing inserted between two bound steps;
  2. **local improvements**, repeated while one succeeds: move a block of 1 to 6 steps, take another
     hunting spot, remove a bind or a flight master, add a flight master, bind at an inn;
  3. **destroy and rebuild**, up to 30 tries: alternately the quests of a random zone or about 30 % of
     the quests at random, rebuilt with up to 30 % random noise on the costs; a better result is kept
     and improved again;
  4. **the final flight-master pass** (FR-045).
- **FR-048**: The search MUST stop at 40 000 evaluations or 30 s of elapsed time in game (60 s of processor
  time on the bench), counted after preparation. With its fixed random seed, the same facts and the same
  number of evaluations MUST give the same route.

#### After the computation

- **FR-049**: The XP shown for objectives and turn-ins MUST be that of the level reached at their place,
  without the rested bonus. The total time shown is the search's: the boarding steps added for the
  directions do not change it.
- **FR-050**: A computation made while steps are done MUST keep the steps done. Its total time is the
  time of the last step done plus the new route's.

### Known Defects (current behaviour to correct)

The maintainer judged these behaviours wrong. They stay as they are until the solver rewrite.

- **KD-001** (FR-022): a straight piece of 300 yd or less is never checked for danger, nor the start of
  a piece. A long walk made of such pieces through passes is never checked at all.
- **KD-002** (FR-040): a pick-up inside a dungeon visit is not checked against its required level.
- **KD-003** (FR-029): the escort's time uses the straight distance, while the leg to it uses the travel
  model (× 1.35, passes, danger, network).

### Open Questions

The maintainer asked to discuss:

- **OQ-001** (FR-022): one point in a dangerous zone makes the **whole** walk 1.5 times as long.
- **OQ-002** (FR-036): fixed objectives follow the nearest-first order of preparation, not the order of
  the quest's data, and the search cannot change it.
- **OQ-003** (FR-036): a purchase is a fixed objective.
- **OQ-004** (FR-034): a dungeon visit's monster XP counts as quest XP, gets no rested bonus, and is
  computed at the level of entry.
- **OQ-005** (FR-015, FR-016): a loot objective takes its level and rank from its first monster, while
  its rate is a mean of all.

Found in the code, left open until the solver rewrite:

- **OQ-006** (FR-034, FR-049): the XP totals shown leave out the rested bonus, which counts for the levels.
- **OQ-007** (FR-045, FR-048): the final flight-master pass ignores the time limit and keeps its best
  insertion even when the route gets worse.
- **OQ-008** (FR-040): a quest with several pick-up places costs 3600 s per place picked up too early.
- **OQ-009** (FR-010, FR-042): a teleport can come before the service step.
- **OQ-010**: quests of the list that exclude each other are not checked.
- **OQ-011** (FR-007): a quest started by an item alone cannot be planned.
- **OQ-012** (FR-038): every "one of" prerequisite present in the list must be turned in, not one.
- **OQ-013** (FR-035): a quest picked up and turned in during one dungeon visit, with objectives
  outside, gets those objectives planned after its turn-in.
- **OQ-014** (FR-047): construction leaves out, without a message, a step it cannot place.
- **OQ-015** (FR-048): the limit is elapsed time, frames of the game included, and inner loops of the
  improvements can exceed it.
- **OQ-016** (FR-018, FR-024): the next objective is chosen in a straight line, while the spot is chosen
  by travel time.
- **OQ-017** (FR-013): the i-th number of the text goes to the i-th objective **located**: an objective
  not located shifts the numbers; a talk or place objective can get a count above 1.
- **OQ-018** (FR-012): an item dropped by monsters is "loot" even when every point located is an
  object's.
- **OQ-019** (FR-015): an elite of unknown level is timed as a normal monster.
- **OQ-020** (FR-016): when Questie's drop data answers nothing, the database's own rates are not read.
- **OQ-021** (FR-029, FR-037): an escort of a quest already in the log is not bound, and an escort with
  several pick-up places is neither bound nor timed on the turn-in.
- **OQ-022** (FR-006): the "Not here" marks are erased during a computation.
- **OQ-023** (FR-021): the mounted speed observed may come from a temporary speed effect.
- **OQ-024** (FR-019): the database's required profession level, given for the pick-up, is used as a
  turn-in requirement.
- **OQ-025** (FR-032): a quest without level or base XP in the database keeps the same XP at every level,
  without the level reduction.

### Key Entities

- **List**: the quests the player wants done; with an optional service shortcut.
- **Step**: one action at one place (pick-up, objective, profession, turn-in, dungeon visit, service,
  teleport, bind, flight master), with its time on the spot, its travel, its XP and the level reached.
- **Network**: the flight points and docks the character can use, with their costs.
- **Order rule**: a step that must come before another, possibly dropped with a warning.
- **Route value**: total time plus penalties, which the search minimises.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The maintainer has validated this specification: every requirement is current behaviour,
  a known defect, or an open question. The open questions are settled at the solver rewrite, not in this
  feature.
- **SC-002**: Every requirement has an automated check that fails when the behaviour of version 0.1.1
  changes. A check of a behaviour under an open question or a known defect is labelled with its
  identifier.
- **SC-003**: The routes of every saved test case are unchanged. This feature changes no behaviour.
- **SC-004**: Every rule of the former inventory that applies to the list is covered here, or is listed
  as out of scope, so the inventory can be deleted.

## Assumptions

- Scope: list mode only, the only mode the player can reach.
- Out of scope:
  - the duration and level goals and the automatic choice of quests, still in the computation's code
    but unreachable. The maintainer's verdicts on that code are kept for the solver rewrite: [!] P-01
    duration goal ties broken by 0.001 × time; [!] P-02 a duration route can exceed its duration; [!]
    P-06 the automatic pre-ranking ignores the required level; [!] P-07 the duration construction counts
    XP earned after the limit;
  - putting quests into the list (prerequisites added, "Add the chain" and its level check), which is
    to be described by its own retrospective specification;
  - the availability and classification of quests, how passes and speeds are learned, and the tracking
    of the Roadbook.
- Distances are in yards and times in seconds. Settings use their default values, with their bounds in
  parentheses.
- This specification describes version 0.1.1. The work it leads to (SC-002) adds tests only, no change
  of behaviour. The defects and questions go to the solver rewrite.
