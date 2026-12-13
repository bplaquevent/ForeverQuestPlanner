# Feature Specification: Roadbook computation left pending

**Feature Branch**: `002-roadbook-pending-compute`

**Created**: 2026-12-04

**Status**: Draft

**Input**: User description: "Même lorsque le roadbook possède des quêtes, son calcul ne se déclenche pas
et le suivi ne s'active pas" (Even when the Roadbook has quests, its computation does not start and its
tracking does not turn on). Observed in game on 0.1.0: quests added to the list inside a dungeon; the
computation failed because the position was unknown; nothing started it again, neither leaving the
dungeon nor clicking the floating Objective button, until a quest was removed from the list.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Computation resumed when the position is known again (Priority: P1)

The player changes the Roadbook list where their position cannot be established (inside a dungeon, or
anywhere the map is unavailable). The computation cannot run and the player is told why. Once the
position can be established again (the player left the instance), the Roadbook is computed without
any action from the player. It is then followed, unless the player paused the tracking.

**Why this priority**: this is the reported defect. Without the fix, the player stays stuck until they
change the list again.

**Independent Test**: with the game faked, add a quest to the list while the position is unknown.
Check that the failure is reported once and that no Roadbook exists. Make the position known and send
a zone change: a computation starts, and its Roadbook is followed.

**Acceptance Scenarios**:

1. **Given** a list with quests, no Roadbook, tracking not paused, and the player inside an instance,
   **When** a quest is added, **Then** the player is told the position is unknown and that the Roadbook
   will be computed once it is known again.
2. **Given** the situation of scenario 1 after the failure, **When** the player leaves the instance and
   the position is known again, **Then** the Roadbook is computed and its first step is followed, with
   no action from the player.
3. **Given** a Roadbook already followed, and a list changed inside an instance (the computation failed;
   the former plan stays followed), **When** the position is known again, **Then** the Roadbook is
   computed again with the changed list, and the steps already done stay done.
4. **Given** the tracking paused by the player, **When** the pending computation runs after the
   position is back, **Then** the Roadbook is computed but not followed: the pause stays.

---

### User Story 2 - The Objective button starts a pending computation (Priority: P1)

The list has quests but no Roadbook is ready: never computed, or its last computation failed. The
player clicks the floating Objective button. The computation starts, and the Roadbook is followed once
it is ready.

**Why this priority**: the player expected the button to work this way. It is their only direct way to
ask for the Roadbook, since no button of the window computes it.

**Independent Test**: with the game faked, a list with quests, no Roadbook and the position known.
Click the Objective button: a computation starts, and its Roadbook is followed.

**Acceptance Scenarios**:

1. **Given** a list with quests and no Roadbook, **When** the player clicks the Objective button,
   **Then** the computation starts and its Roadbook is followed once it is ready.
2. **Given** a list with quests, no Roadbook and the player still inside an instance, **When** the
   player clicks the Objective button, **Then** the player is told again that the position is unknown,
   and the computation stays pending (User Story 1).
3. **Given** an empty list and no Roadbook, **When** the player clicks the Objective button, **Then**
   the behaviour is unchanged: the window opens on the Roadbook tab.
4. **Given** a computation in progress, **When** the player clicks the Objective button, **Then** the
   behaviour is unchanged: no second computation starts.
5. **Given** a list waiting for a computation, a former Roadbook and the player still inside an instance,
   **When** the player right-clicks the Objective button, **Then** the steps panel is shown and no
   computation starts.

---

### User Story 3 - Computation pending at login (Priority: P2)

The player logs in or reloads the interface. The list has quests, but no Roadbook was saved: the last
computation failed, or the session ended before it finished. The Roadbook is computed as soon as the
position is known, then followed unless the tracking is paused.

**Why this priority**: this is the same defect after a logout or a reload. It is rarer than the first
two cases.

**Independent Test**: with the game faked, saved data with a list of quests and no Roadbook. Run the
login: once the position is known, a computation starts, and its Roadbook is followed.

**Acceptance Scenarios**:

1. **Given** a saved list with quests, no saved Roadbook and tracking not paused, **When** the player
   logs in at a place where the position is known, **Then** the Roadbook is computed and followed.
2. **Given** the same saved data, **When** the player logs in inside an instance, **Then** the
   computation waits until the position is known (User Story 1), with no repeated error message.

---

### Edge Cases

- The position stays unknown for a long time (a long dungeon run). The computation is not retried
  repeatedly, and the player gets no repeated message. It runs once when the position is known again.
- Several events tell that the position may have changed (zone change, entering the world). Only one
  computation runs.
- The list becomes empty while a computation is pending. Nothing is computed, and the behaviour of an
  emptied list is unchanged.
- "Empty" is used while a computation is pending. Nothing is computed afterwards.
- The computation fails for a reason other than the position (no quest can be planned: quest giver
  or turn-in not located…). The message is unchanged, with no automatic retry. A click on the Objective
  button, or a change of the list, tries again.
- A computation is already running when the position comes back. No second one starts. The running one
  takes the current list into account, or the pending state stays until a computation succeeds.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The Roadbook MUST be recorded as waiting for a computation when its list has quests and
  the last computation requested could not produce a Roadbook from that list because the position was
  unknown.
- **FR-002**: When the position of the player becomes known again while a computation is waiting, the
  Roadbook MUST be computed once, without any action from the player.
- **FR-003**: When a computation produces a Roadbook, the waiting state MUST end. The Roadbook MUST then
  be followed unless the player paused the tracking (the existing pause rule is unchanged).
- **FR-004**: A click on the floating Objective button MUST start the computation when the list has
  quests and no Roadbook exists, or when a computation is waiting. The Roadbook MUST then be followed
  once it is ready. When a Roadbook exists and the position is still unknown, a click acts on that
  Roadbook as when no computation is waiting; the waiting computation runs by itself when the position
  is known again (FR-002).
- **FR-005**: At login or after a reload, a list with quests and no saved Roadbook MUST be treated as
  waiting for a computation (FR-002 applies).
- **FR-006**: When a computation cannot run because the position is unknown, the player MUST be told
  so once, and told that the Roadbook will be computed when the position is known again. The message
  MUST NOT be repeated while the position stays unknown, unless the player asks again (a click on the
  Objective button).
- **FR-007**: While the list is waiting for a computation, the former Roadbook, if any, MUST stay as it
  is and stay followed (unchanged behaviour). The waiting computation MUST keep its steps already done.
- **FR-008**: These behaviours MUST NOT change: an empty list, "Empty", a computation in progress
  (one at a time), the pause of the tracking, and a failure for a reason other than the position.
- **FR-009**: Every new message MUST be translated into every supported language.

### Key Entities

- **Pending computation**: the fact that the Roadbook list has changed, or has not yet produced a
  Roadbook, since the last computation that succeeded. It ends when a computation succeeds, when the
  list is emptied, or on "Empty".

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After a list change made inside an instance, the Roadbook is computed and followed with
  no action from the player once the instance is left, in 100% of the test cases.
- **SC-002**: One click on the Objective button is enough to get a followed Roadbook when the list has
  quests and the position is known, in 100% of the test cases.
- **SC-003**: While the position stays unknown, the player gets at most one message per request (a
  list change or a click), never one per zone or world event.
- **SC-004**: Every existing check and test still passes. The routes of the saved test cases are
  unchanged.

## Assumptions

- "Position unknown" is the case the computation already reports with "Unknown position (in an
  instance or map unavailable)." No other cause of failure is retried automatically.
- The pending state need not be saved itself. At login, a list with quests and no saved Roadbook is
  enough to know a computation is due (FR-005). A list with a saved Roadbook is already computed again
  when the tracking resumes at login.
- A click on the Objective button is an explicit request. It starts a pending computation even when
  the tracking is paused, and it turns the tracking on (as the click already does for a computed
  Roadbook that is not followed).
- No button of the window is added. The automatic computation and the Objective button cover the need.
- Defect fix: released as a patch version (0.1.1).
