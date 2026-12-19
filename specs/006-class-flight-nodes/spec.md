# Feature Specification: Class flight nodes and flight masters activated out of turn

**Feature Branch**: `006-class-flight-nodes`

**Created**: 2026-12-08

**Status**: Draft

**Input**: User description: "Il a 2 étapes similaires `Activer le vol de Reflet-de-Lune`. Le premier maître
de vol (Faustron) n'a pas validé l'étape tout de suite lorsque je lui ai parlé... Ensuite Bunthen ne propose
qu'un vol vers Thunder Bluff et l'étape ne se valide pas lorsque je lui parle. Il ne propose pas de voir les
destinations mais seulement un dialogue pour aller à Thunder Bluff." (Two similar steps "Activate the
Moonglade flight". The first flight master, Faustron, did not end his step at once when spoken to. Then
Bunthen only offers a flight to Thunder Bluff and his step does not end: he shows no destinations, only a
dialogue to go to Thunder Bluff.) Observed in game on 0.2.1 with a level 10 Tauren druid in Moonglade
(captures of `/fqp dump`, 2026-12-08).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A class flight is known, never to activate (Priority: P1)

Some flight points fly one class only (OpenMap's flight data names that class): the druids' flight master
of Nighthaven offers, by dialogue, a free one-way flight to the faction's capital. Such a flight point has no
flight map and nothing to learn: it is available to its class from the start. The Roadbook never asks to
activate it, and a route may use its flight like any known flight, taken alone: a dialogue flies to its own
destination only.

**Why this priority**: this is the reported defect: the step can never end, so the Roadbook stays stuck on
it until the player skips it, and a free flight is ignored.

**Independent Test**: with the game faked, a druid character in Moonglade with no flight point learned
there: the class flight point counts as known, no "activate" step is planned for it, and a route from
Nighthaven to Thunder Bluff may use its flight. With the Kaiju-Gozu capture, the test bench plans no
activation step at the class flight point.

**Acceptance Scenarios**:

1. **Given** a druid character near Nighthaven, the class flight point not in OpenMap's learned flights,
   **When** the Roadbook is computed, **Then** no step asks to activate that flight point.
2. **Given** the same character with quests near Thunder Bluff, **When** the Roadbook is computed, **Then**
   the class flight to Thunder Bluff is available to the route as a known flight (taken when it is the
   fastest way).
3. **Given** a character of another class, **When** the Roadbook is computed, **Then** the class flight
   point is neither activated nor flown (as today).
4. **Given** a druid character in Moonglade with quests near the Crossroads, **When** the Roadbook is computed,
   **Then** the route takes the class flight to Thunder Bluff, then the flight from Thunder Bluff to the
   Crossroads: two steps, never one flight from Nighthaven to the Crossroads (found in game on 2026-12-19).
5. **Given** a saved Roadbook that holds an activation step for a class flight point (computed before this
   fix), **When** it is followed, **Then** that step counts as done without any action from the player.

---

### User Story 2 - A flight master activated out of turn ends its step at once (Priority: P2)

The player talks to a flight master of the Roadbook whose step is not the current one (the steps of two
nearby flight masters, taken in the other order). When the flight map opens and the flight point is learned,
that activation step is done at once; the current step stays current.

**Why this priority**: the step ended late (the player did not know whether the activation counted), but
the Roadbook was not blocked.

**Independent Test**: with the game faked, a Roadbook whose current step activates flight master A and a
later step activates flight master B: open B's flight map, B's node becomes learned; B's step is done, A's
step stays current and is not done.

**Acceptance Scenarios**:

1. **Given** a Roadbook whose current step activates A and a later step activates B, **When** the player
   opens B's flight map and B's flight point becomes learned, **Then** B's step is marked done and A's step
   stays current.
2. **Given** the same Roadbook, **When** the player opens B's flight map, **Then** A's step is not marked
   done (opening a flight map ends only the steps whose flight point is learned, or the current one when the
   player stands at it, as today).

---

### Edge Cases

- The class flight is one-way (Nighthaven to the capital): the route may take it from Nighthaven, never
  towards it.
- The class flight starts from a dialogue, not from the flight map: following a travel step on it (take-off,
  landing, arrival) works as for any flight, or the route does not use it until it does (the plan decides,
  with its test).
- A class flight point of another faction (Alliance druids' Nighthaven node for a Horde druid) stays
  unusable, as every flight point of another faction.
- A character whose class is unknown at the moment of the computation: class flight points count as not
  usable (as today).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: A flight point that OpenMap's flight data restricts to one class MUST count as known to a
  character of that class and of a faction it serves, from the start, without being learned at a flight map.
- **FR-002**: The Roadbook MUST NOT plan a step to activate a flight point that counts as known (FR-001
  included): spec 003 FR-045 applies to the flight points not known yet, class flight points excluded for
  their class.
- **FR-003**: The routes MUST be able to use the paths of a class flight point known by FR-001, with their
  direction, length and cost from OpenMap's flight data, each one alone: the flight master offers it by a
  dialogue, so it reaches only its own destination, a route goes on from there with another flight, and no flight
  of a flight map passes through a class flight point.
- **FR-004**: A saved activation step whose flight point counts as known (FR-001 included) MUST count as
  done.
- **FR-005**: When a flight map opens, every activation step of the Roadbook not done yet whose flight point
  is now learned MUST be marked done, whichever step is current; the current step keeps the rule of today
  (done when its flight point is learned or when the player stands at it).
- **FR-006**: Which flight points are restricted to a class MUST be read from OpenMap's flight data (its
  class field), never from a hand-written list (constitution, Game Data).

### Key Entities

- **Class flight point**: a flight node of OpenMap's data that flies one class only; its faction, its
  position, its paths (one-way, free, to the capital), the class it serves.
- **Activation step**: a Roadbook step "activate the flight of <place>" tied to one flight node.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With a capture of a druid near Nighthaven taken after the fix (`/fqp dump`), the test bench
  plans no activation step for the class flight point of Nighthaven; the saved cases keep their routes
  (`tools/bench_compare.sh`), the solver being unchanged.
- **SC-002**: Every acceptance scenario of User Stories 1 and 2 has its automated test, and `tools/test.sh`
  passes.
- **SC-003**: In game, a druid in Moonglade gets no step at Bunthen Plainswind that cannot be ended, and talking to
  a flight master of a later step ends that step within a second.

## Assumptions

- OpenMap's flight data marks the druids' Nighthaven nodes (62 Alliance, 63 Horde) with the class `DRUID`,
  documented as "the one class it flies"; no other class node exists in the current data.
- A class flight is available to every character of its class at any level (the dialogue was offered to a
  level 10 druid); no level condition is modelled.
- The flight time and cost of a class flight come from its path in OpenMap's data, as for any flight.
- Out of scope: the titles of two activation steps of the same place (with the class node gone, no such
  pair remains in the current data); flight points of another faction.
