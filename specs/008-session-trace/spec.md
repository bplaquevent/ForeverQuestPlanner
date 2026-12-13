# Feature Specification: Session trace for analysis

**Feature Branch**: `008-session-trace`

**Created**: 2026-12-09

**Status**: Draft

**Input**: User description: "Compléter les traces de `/fqp trace` avec un relevé régulier de position et une
liste des événements en jeu, y compris ceux que l'addon n'exploite pas actuellement. Prévoir des garde-fous pour
ne pas obtenir des traces trop volumineuses en mémoire. Prévoir un message bien visible lorsque la trace atteint
une taille critique nécessitant un reload ? Idéalement une fenêtre présentant un bouton pour reload. Prévoir
également les outils nécessaires à l'analyse de ces traces afin de pouvoir détecter des bugs ou des
optimisations possibles. Le but est de te soumettre ces traces pour analyse et non pas effectuer une analyse
déterministe seule." (Complete the `/fqp trace` traces with a regular position sample and the game events,
including those the addon does not use today; guards against traces too large in memory; a visible message,
ideally a window with a reload button, when the trace reaches a critical size; the tools to analyse the traces
to find bugs or optimisations, the traces being submitted to the assistant for analysis rather than analysed by
a deterministic tool alone.)

Clarified with the maintainer before writing: when the trace is full, the sessions rotate (current and previous,
like a rotated log); the trace stays off by default; an extraction tool plus a written analysis procedure.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The trace follows the player's moves (Priority: P1)

With the trace on, the addon records where the player is at regular moments while moving, and at every change of
zone, flight, teleport, death or resurrection, beside the Roadbook's own entries it records today. Reading the
trace, one sees the path actually walked against the route the Roadbook planned.

**Why this priority**: the Roadbook's errors and its estimates (travel, time on the spot, detours, dead-end
passes, adaptive checks) can only be judged against where the player really went and when.

**Independent Test**: with the game faked, the player moving along a line then standing still: positions are
recorded while moving and none while still; a zone change and a flight's start and end are recorded at once.

**Acceptance Scenarios**:

1. **Given** the trace on and the player walking, **When** time passes, **Then** a position is recorded at
   regular intervals, each with its time, map, coordinates and zone.
2. **Given** the trace on and the player standing still, **When** time passes, **Then** no new position is
   recorded until the player moves again.
3. **Given** the trace on, **When** the player changes zone, takes or ends a flight, is teleported, dies or is
   resurrected, **Then** the position is recorded at that moment, with what happened.
4. **Given** the trace off, **When** the player moves, **Then** nothing is recorded.

---

### User Story 2 - The trace records the game events, used by the addon or not (Priority: P1)

With the trace on, the addon records a set of game events that tell what the player did: quests (accepted,
objective progress, completed, turned in, abandoned), experience gained and its source, level reached, combats
(start and end), deaths, flights and transports, spells of the player (hearthstone, teleports, mounts),
merchants, trainers, mail and bank, rest state, group changes, and the player's actions in the addon (Objective
button, steps panel, map, settings, commands). Events the addon does not use today are recorded too.

**Why this priority**: the differences between what the Roadbook expected and what the player did are where
bugs and optimisations show; most of them are in events the addon does not listen to today.

**Independent Test**: with the game faked, each kind of event of the recorded set fired once: one entry per
event, with its time, kind and figures; an event outside the set leaves no entry.

**Acceptance Scenarios**:

1. **Given** the trace on, **When** the player gains experience by killing a monster and by turning in a quest,
   **Then** both gains are recorded with their amount and their source.
2. **Given** the trace on, **When** a combat starts and ends, **Then** its start and end are recorded.
3. **Given** the trace on, **When** the player clicks the Objective button or a step of the panel, **Then** the
   action is recorded with the step it concerns.
4. **Given** the trace on, **When** another player's name or a chat text appears in an event, **Then** it is not
   recorded (only kinds and figures).

---

### User Story 3 - The trace never grows beyond a set size, and the player is told in time (Priority: P2)

The trace of the current session has a maximum size. When it comes close, a window the player cannot miss tells
that the trace must be written to disk and offers a button that reloads the interface. At the next load, the
trace of the session that ended becomes the "previous" one and a new current trace starts; the one that was
previous before is dropped. An ordinary reload, while the trace is far from its limit, does not rotate: the
current trace goes on, with a mark of the reload.

**Why this priority**: without guards, the saved data would grow without end and slow the loading of the game;
without a warning, the start of a session would be lost silently.

**Independent Test**: with the game faked and a small maximum: entries added up to the warning threshold show
the window once; its button asks for a reload; a load after a full session rotates, a load after a short one
does not.

**Acceptance Scenarios**:

1. **Given** the trace on and the current trace reaching the warning threshold, **When** an entry is added,
   **Then** the window appears once, saying how full the trace is, with a button to reload and one to close it.
2. **Given** the window closed without reloading, **When** the trace reaches its maximum, **Then** the oldest
   entries of the current session are dropped, a mark records how many were dropped, and the warning shows again.
3. **Given** a load after a session past the warning threshold, **When** the addon starts, **Then** the current
   trace becomes the previous one and a new current trace starts.
4. **Given** a load after a short session, **When** the addon starts, **Then** the current trace goes on, with a
   mark of the reload.
5. **Given** `/fqp trace clear`, **When** it runs, **Then** both the current and the previous traces are emptied.

---

### User Story 4 - The traces are handed over for analysis (Priority: P2)

An extraction tool run outside the game reads the saved data, takes the current and previous traces of a
character, removes what identifies the player, and writes a readable report: a timeline of the entries, and
summaries that make the analysis easier (time per Roadbook step planned and actual, time on the spot, distance
walked against planned, jumps of position, recomputations and their gains, events per kind, gaps). A written
procedure, kept in the project, tells how to produce the report and what to look for in it, so that the
maintainer can ask for an analysis and get bugs and optimisations argued from the trace's own entries.

**Why this priority**: the trace is only useful once read; the analysis is the assistant's, the tool prepares
it, it does not replace it.

**Independent Test**: on a saved trace kept in the repository (anonymised), the tool writes the report; the
report holds no character or realm name and its summaries match the entries.

**Acceptance Scenarios**:

1. **Given** the saved data of a traced session, **When** the tool runs for a character, **Then** it writes the
   report of the previous and current traces, in time order, the reloads marked.
2. **Given** a trace, **When** the report is written, **Then** the character's and realm's names are replaced,
   and no other player's name appears.
3. **Given** a trace with a step whose actual time is far from its planned time, **When** the report is written,
   **Then** the summary lists that step with both times.
4. **Given** the written procedure, **When** the maintainer asks for an analysis of a session, **Then** the steps
   to follow (save, extract, read, report findings with the entries that support them) are known.

### Edge Cases

- The player logs out without reloading: the game writes the saved data at logout as at a reload; the next load
  rotates or not by the same rule.
- The game crashes: what was not written to disk is lost; the trace says nothing about it (no entry can).
- Two characters traced: each has its own current and previous traces.
- A position cannot be read (inside an instance, loading screen): no position is recorded, the event is.
- An event of the recorded set does not exist on this client: it is not listened to, without error.
- A saved trace of the former form (text lines): it is kept, readable by the tool, as the previous trace.
- The trace turned off mid-session: recording stops at once; the entries stay until cleared.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: With the trace on, the position of the player MUST be recorded at regular intervals while the
  player moves, and not while still; each position entry holds its time, map, coordinates and zone.
- **FR-002**: The position MUST also be recorded at once at a change of zone, the start and end of a flight or a
  transport, a teleport, a death and a resurrection. The kind of instance the player is in (none, dungeon,
  raid…) MUST be recorded at the start, at entering the world and at a change of zone area.
- **FR-003**: With the trace on, the events of the recorded set (User Story 2) MUST each give one entry, with its
  time, kind and figures, whether the addon uses the event otherwise or not.
- **FR-004**: The player's actions in the addon (Objective button, steps panel, map, settings, commands, the
  Roadbook list's buttons) and their answers to the addon's questions MUST be recorded with the step, quest or
  setting they concern.
- **FR-005**: The Roadbook's entries recorded today (plan saved or emptied, step marked, focus, list, recompute,
  adaptive check, teleports) MUST stay, in the same timeline as the new entries.
- **FR-006**: Entries MUST hold only kinds and figures of the player's own play: never a chat text nor another
  player's name.
- **FR-007**: The current trace MUST have a maximum size; past it, the oldest entries of the current session are
  dropped and a mark records how many.
- **FR-008**: When the current trace reaches the warning threshold, a window MUST tell the player, once per
  crossing, how full it is, with a button that reloads the interface and a button that closes the window.
- **FR-009**: At a load, a current trace past the warning threshold MUST become the previous trace (the former
  previous one dropped) and a new current trace start; otherwise the current trace goes on with a reload mark.
- **FR-010**: `/fqp trace on` / `off` / `clear` MUST keep their meaning; `clear` empties both traces; the trace
  stays off by default.
- **FR-011**: The change of the saved trace's form MUST come with a numbered migration step and its test
  (constitution, Saved Data Migrations); a former trace is kept, never erased because its form changed.
- **FR-012**: An extraction tool, run outside the game, MUST write a report of a character's previous and
  current traces: a timeline and the summaries of User Story 4, the character's and realm's names replaced.
- **FR-013**: A written procedure in the project MUST tell how to produce the report and what to look for, and
  ask that every finding cite the entries it rests on.
- **FR-014**: The events of the recorded set MUST be named by the game's own event names; the set is the addon's
  configuration, one list in one place, and an event absent from the client is skipped without error.
- **FR-015**: Every text the player sees (window, messages) MUST go through the translations, in every supported
  language.

### Key Entities

- **Trace entry**: one thing that happened: time, kind (position, game event, addon action, Roadbook entry,
  mark), and its figures (position, step, amounts).
- **Current trace**: the entries of the session going on, bounded by the maximum size.
- **Previous trace**: the current trace of the session before the last rotation, kept until the next one.
- **Mark**: an entry the trace writes about itself (reload, rotation, entries dropped, trace on or off).
- **Report**: the tool's output for one character: timeline and summaries, anonymised.
- **Analysis procedure**: the written steps to produce a report and analyse it.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: One hour of ordinary play (walking, fights, quests, one flight) fills at most half of the current
  trace's maximum size.
- **SC-002**: With the trace on, the player notices no slowdown: recording an entry takes on average under a
  tenth of a millisecond, measured in game over a session.
- **SC-003**: In every test where the trace reaches its maximum, the window was shown before the first entry was
  dropped.
- **SC-004**: The tool writes the report of a full current and previous trace in under 10 seconds, and the
  report holds no character, realm or other player's name.
- **SC-005**: From one traced session of the maintainer, the analysis either explains the two anomalies seen on
  2026-12-06 (adaptive searches in pairs, "gain mismatch" after a cancelled service) or shows that they did not
  occur, citing the entries.
- **SC-006**: Every acceptance scenario of User Stories 1 to 4 has its automated test, and `tools/test.sh` passes.

## Assumptions

- Default figures, to tune in the plan from measures: a position at most every 5 seconds while moving and only
  after 20 yards or more; a current trace of 5000 entries; the warning at 80 %.
- The saved data are written by the game only at a reload or a logout (platform behaviour); a reload is the way
  to put the trace on disk during play.
- The trace stays per character, in the character's saved data, as today.
- The extraction tool reads the saved data file on the maintainer's computer; the report is written outside the
  repository unless the maintainer keeps one as a test case (anonymised).
- The analysis procedure is a project skill for the assistant; it adds no command to the game.
- Out of scope: any automatic change of the Roadbook or of its estimates from the trace (estimates stay set by
  the player, never learned automatically); sending traces anywhere from the game; the combat log.
