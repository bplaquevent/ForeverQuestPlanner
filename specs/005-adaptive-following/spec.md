# Feature Specification: Adaptive following of the Roadbook

**Feature Branch**: `005-adaptive-following`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "Adaptive following: the Roadbook adapts itself when the player leaves the planned
route." Observed in game on 0.2.0: after a transport that took the player far from the next step and close to
another one, the Roadbook stayed as it was; the 150 yd radius of "steps on the spot first" (spec 003 FR-041) is
small on the map; a turn-in of a completed quest passed nearby did not compute the Roadbook again.

## Clarifications

### Session 2026-12-06

- Q: Should the player be able to set or turn off the adaptive following in the settings window? → A: No
  setting: the threshold is fixed, and the player pauses the tracking to stop any computation.
- Q: Must the new order keep the level limit of "steps on the spot first" (quest level at most the character's
  + 2, − 2 for an elite quest)? → A: No: the solver alone chooses the order, as at the first computation.
- Q: What gain triggers a new computation? → A: 30 s, fixed, without a share of the time left.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The plan follows the player's real position (Priority: P1)

While the Roadbook is followed, the player goes somewhere the plan did not foresee: a transport, a flight, a
teleport, or simply a walk in another direction. From the new position, another order of the steps to come
would take clearly less time. The Roadbook is computed again by itself, the steps done stay done, and the
player is told how much time the new order saves.

**Why this priority**: this is the Roadbook's role (every quest of the list in the least time), kept true when
the player does not follow the plan to the letter. It is the reported limitation.

**Independent Test**: with the game faked, a followed Roadbook of two distant groups of steps, the first group
next. Move the player (arrival by flight, by teleport, by walking) to the second group. A computation starts
within seconds, and its first step is in the second group.

**Acceptance Scenarios**:

1. **Given** a followed Roadbook whose next step is far away, **When** the player arrives by transport near a
   later step so that doing it first saves more than the threshold (FR-002), **Then** the Roadbook is computed
   again, that step comes first, and the player is told the time saved.
2. **Given** a followed Roadbook, **When** the player walks near the turn-in of a quest already completed and the
   turn-in first saves more than the threshold, **Then** the Roadbook is computed again with it first.
3. **Given** a followed Roadbook, **When** the player is at a place where no other order saves more than the
   threshold, **Then** nothing is computed and the player is not told anything.
4. **Given** the new order computed, **When** it is no better than the former (the search found nothing), **Then**
   the former Roadbook stays and the player is told once.

---

### User Story 2 - No needless computation (Priority: P1)

The check is frequent and cheap; a computation is not. The Roadbook is computed again only for a clear gain,
never twice for the same situation, and never while the player is busy or has paused the tracking.

**Why this priority**: a computation lasts up to 30 s and replaces the plan; a plan that changes at every step
cannot be followed.

**Independent Test**: with the game faked, a gain just below the threshold: no computation. A gain above it: one
computation, none again while the position, the list, the plan and the ways back do not change.

**Acceptance Scenarios**:

1. **Given** a gain below the threshold, **When** the check runs, **Then** no computation starts.
2. **Given** a computation that ended without a better plan, **When** the check runs again at the same place with
   the same list, **Then** no computation starts.
3. **Given** the player flying, in combat, dead, with a service pending, a computation under way, or the tracking
   paused, **When** the check is due, **Then** it does not run.
4. **Given** the check running while the game is played, **When** its cost is measured in game, **Then** it
   stays small enough not to be noticed (SC-002).

---

### User Story 3 - One rule replaces "steps on the spot first" (Priority: P2)

The fixed 150 yd radius and the capital rule of "steps on the spot first" go away: the time criterion of User
Story 1 covers them, by walking, by mount or by transport. The order rules of the solver still decide what can
come first (a turn-in needs its objectives done, a pick-up its required level).

**Why this priority**: two rules for the same need would be two answers (DRY); the old one is the one that
failed in game.

**Independent Test**: the checks of spec 003 FR-041 are replaced by checks of this spec; no `NEARBY_RADIUS`
remains.

**Acceptance Scenarios**:

1. **Given** the player in a capital next to steps whose first position is another zone, **When** doing the
   steps of the city first saves more than the threshold, **Then** the Roadbook is computed again with them first.
2. **Given** a step that cannot come first by the order rules, **When** the player stands next to it, **Then**
   no computation starts for it.

---

### Edge Cases

- The player stands between two steps: the gain is measured from the real position; if it is under the
  threshold, nothing happens.
- The list changes during a check: the check is dropped; the change of the list computes as it does today.
- The position is unknown (instance, no map): no check, no message.
- A computation fails (no position, quest giver not located): the former plan stays, as today; no retry before the
  situation changes.
- A step done meanwhile: the check restarts from the plan as it is.
- A saved order whose flight path or bind the facts no longer hold (flight point learned meanwhile, inn gone): the
  keys do not match, the facts are read again (FR-004).
- A Roadbook saved by 0.2.0 or before: followed with the new rule without migration.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: While the Roadbook is followed, the player is not busy (flying, on a boat or a zeppelin, in combat,
  dead), no service is pending, no computation is under way and the tracking is not paused, the Roadbook MUST
  compare, from the player's position, the time left of the saved order of the steps to come with the time of the
  best order found by a short search. Both times MUST come from the solver (spec 004 FR-003). The player is on a
  boat or a zeppelin while the position moves faster than 1.5 times the player's travel speed between two checks;
  the check comes back at the arrival (FR-003) or once the position moves at the player's speed again.
- **FR-002**: When the best order saves at least the threshold, 30 s, the Roadbook MUST be computed again from the player's position, the steps done staying (spec 003
  FR-050). The player MUST be told that a faster order was found and how much time it saves.
- **FR-003**: The check MUST run every 3 s and at each arrival (end of a flight, hearthstone or teleport, change
  of zone by a transport), at most one at a time.
- **FR-004**: A check MUST NOT start a search again while the position has not moved by at least ten seconds of
  travel at the player's speed, and the list, the saved plan and the ways back (spec 003 FR-042) have not
  changed since the last search. A computation that ended without a better plan counts as a search. A search whose saved
  steps do not match the facts read (the game's quest log not yet following a step just done) keeps no facts: the
  next search reads them again.
- **FR-005**: The check MUST be spread over frames so that the game stays playable. Its elapsed time per
  check MUST be measured in game and recorded (SC-002).
- **FR-006**: What can come first MUST follow the solver's order rules (a turn-in after its objectives, a pick-up
  at its required level, glued steps together), never a rule of the check itself. The level limit of the objectives that "steps on the spot first" applied
  (spec 003 FR-041) MUST NOT be kept: the new order is chosen by the solver alone, as at the first computation.
- **FR-007**: The rule "steps on the spot first" of spec 003 FR-041 (150 yd, capital) MUST be replaced by this
  specification: its constants and checks are removed (spec 003 FR-041 is amended).
  The settings window gets no new setting: the threshold of FR-002 is fixed.
- **FR-008**: The replanning on arrival of a transport that does not reach its destination
  (`CP.CheckLanding`, `CP.Reroute`), the recomputations on changed ways back and on steps done ahead MUST be
  unchanged; a cooldown ended at its saved end, and the planned use of a way back (read once arrived, never during
  the loading screen), are not changes of the ways back.
- **FR-009**: Every new message MUST be translated into every supported language.
- **FR-010**: No saved data MUST change structure; if one does, it comes with its migration.

### Key Entities

- **Saved order**: the steps to come of the saved Roadbook in order, with the flight paths it activates and the binds
  it makes (spec 003 FR-044, FR-045); the teleports and the boardings are not part of it: the solver adds them.
- **Gain**: the time left of the saved order minus the time of the best order found, both from the player's
  position.
- **Search state**: the position, the list, the saved plan and the ways back at the last search; it decides
  whether a new search is due (FR-004). It is not saved.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On 100 generated Roadbooks (fixed seed) of two distant groups of steps, with the player moved to
  the second group, the Roadbook is computed again with that group first in 100 % of the cases whose gain is at
  least the threshold, and in none whose gain is below it.
- **SC-002**: A check takes less than 20 ms of elapsed time per frame in game, and less than 1 s in all,
  measured on a saved 20-quest case and recorded.
- **SC-003**: A same situation (position, list, plan, ways back) triggers at most one computation.
- **SC-004**: In game, the three observed situations (arrival by transport near another step, walking next to a
  completed turn-in, a capital with steps in another zone first) each compute the Roadbook again within 10 s.
- **SC-005**: Every existing check and test passes, except the checks of spec 003 FR-041 (steps on the spot
  first), which are replaced by the checks of this specification; the routes of the saved test cases are
  unchanged.

## Assumptions

- The threshold (30 s) and the 3 s rhythm are first values, fixed in the code and tuned in game by a new
  version; the player has no setting for them (pausing the tracking stops every computation).
- The short search reuses the solver's evaluation and search (spec 004); the plan decides whether it needs a
  function of its own.
- The turn-in observed in game (completed quest, no computation) is checked against this rule: if the cause is
  something else, a defect is opened separately.
- A feature: released as a minor version (0.3.0).

