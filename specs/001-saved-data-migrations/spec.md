# Feature Specification: Saved Data Migrations

**Feature Branch**: `001-saved-data-migrations`

**Created**: 2026-12-04

**Status**: Draft

**Input**: User description: "After an update of the addon, a player's saved data whose structure
changed is migrated automatically at the next login, from whatever version produced it to the
current one, instead of being erased."

## Clarifications

### Session 2026-12-03

- Q: Which saved data is migrated at login? → A: All the live data the addon saves: the player's
  data (ForeverQuestPlannerSettings: each character's settings, list and Roadbook, and what the
  addon learned in game) and the quest log images (ForeverQuestPlannerDB).
- Q: Are test bench captures (/fqp dump) migrated? → A: A capture is a snapshot: it keeps the
  structure version that produced it and is never migrated in the saved file. The test bench
  migrates it in memory when it reads it, from its version to the current one, with the same steps
  as the game; this holds for the captures saved by the game and for their copies kept in the
  repository.
- Q: How many captures are kept? → A: One per character, as today: a new capture replaces the
  previous one of the same character.
- Q: What if the data was saved by a newer version of the addon than the one installed? → A: The
  addon leaves the data untouched and disables itself, telling the player that its newer version is
  needed.
- Q: What if a migration step fails at login? → A: Nothing is changed; a copy of all the data as it
  was before the migration (every character's and the shared data) is kept; the addon disables
  itself but its two erase commands stay available; the message gives the ways out in order:
  install the previous version back, wait for a fixed version (reporting the bug), erase the
  characters' data (/fqp reset), and only if that is not enough erase everything (/fqp reset all),
  saying exactly what each erase loses.
- Q: What becomes of that copy when a fixed version arrives? → A: If the player erased their data
  meanwhile, the fixed version asks at login whether to get back the former data (migrated) in
  place of the current data; whatever the answer, the copy is then deleted. Without an erase, the
  migration simply takes the untouched data and the copy is deleted.
- Q: Does the copy include the test bench captures? → A: No: captures are never migrated at login,
  so a failure leaves them untouched.

### Session 2026-12-04

- Q: What if the kept copy still cannot be migrated by the fixed version? → A: It stays kept, the
  player is told once with the error, the addon works with the current data, and nothing is asked.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Data kept across an update (Priority: P1)

A player updates the addon to a version whose saved data structure changed. At their next login,
their settings, quest list, Roadbook and what the addon learned in game are converted to the new
structure without any action, and everything works as before the update.

**Why this priority**: today such an update erases the player's data; this is the purpose of the
feature and what makes structure changes allowed again.

**Independent Test**: save data with one structure version, load it with a version whose structure
is two steps further, and check that every value is found again in its new place.

**Acceptance Scenarios**:

1. **Given** data saved by a version one structure step behind, **When** the player logs in with
   the updated addon, **Then** the data is in the current structure, nothing the player had is lost,
   and no message is shown.
2. **Given** data saved several structure steps behind (versions skipped), **When** the player logs
   in, **Then** every intermediate step is applied in order and the data is in the current
   structure.
3. **Given** data already in the current structure, **When** the player logs in, **Then** nothing is
   changed.
4. **Given** data saved before structure versions were recorded, **When** the player logs in,
   **Then** it is taken as the first structure version and migrated from there.
5. **Given** a quest log image saved in a former structure, **When** the player logs in, **Then** it
   is migrated like the rest of the data.

---

### User Story 2 - Failed migration, nothing lost (Priority: P2)

A migration step fails at login (a bug of the step, unexpected data). The player's data stays as it
was, a copy of it is kept, and the player is told clearly how to get out of the situation.

**Why this priority**: a migration bug must never cost the player their data, and the player must
never be stuck.

**Independent Test**: make a step fail on purpose and check the data, the copy, the message, and
that the erase commands still work while the addon is disabled.

**Acceptance Scenarios**:

1. **Given** a step that fails, **When** the player logs in, **Then** the saved data is exactly as
   before the login, a copy of all of it (every character's and the shared data, without the test
   bench captures) is kept, and the addon is disabled.
2. **Given** that failure, **When** the message is shown, **Then** it tells, once, the error and the
   ways out in order: install the previous version back; wait for a fixed version and report the
   bug; `/fqp reset`, which erases every character's settings, quest lists, Roadbooks and captures
   but keeps what was learned in game; and only if that is not enough, `/fqp reset all`, which also
   erases what was learned in game (zone passes, teleport arrivals, hearthstone places, mount
   speeds).
3. **Given** the addon disabled by that failure, **When** the player types `/fqp reset` or
   `/fqp reset all`, **Then** the erase happens as when the addon works, and the copy is kept.
4. **Given** a kept copy and a fixed version installed, **When** the player had not erased their
   data, **Then** the data is migrated, the addon works, and the copy is deleted.
5. **Given** a kept copy and a fixed version installed, **When** the player had erased their data,
   **Then** the addon asks at login whether to get back the former data in place of the current
   data; on yes, the copy is migrated and replaces the current data; on no, the current data is
   kept; in both cases the copy is then deleted.
6. **Given** a kept copy, erased data and a fixed version that still cannot migrate the copy, **When**
   the player logs in, **Then** the copy stays kept, the player is told once with the error, the addon
   works with the current data, and nothing is asked.

---

### User Story 3 - Data from a newer version (Priority: P3)

A player installs back an older version of the addon while their data was saved by a newer one.
The older version does not know that structure: it leaves the data untouched and says so.

**Why this priority**: rare, but the data must survive going back and forth between versions.

**Independent Test**: load data whose structure version is beyond the current one and check that it
is unchanged and that the addon is disabled with its message.

**Acceptance Scenarios**:

1. **Given** data whose structure version is newer than the addon's, **When** the player logs in,
   **Then** nothing is changed, the addon is disabled, and it tells the player that its newer version
   is needed.
2. **Given** that situation, **When** the player installs the newer version back, **Then** everything
   works as before.

---

### User Story 4 - Old captures still usable by the test bench (Priority: P4)

A developer runs the test bench on a capture made by an older version of the addon (saved by the
game or kept in the repository). The bench migrates it in memory and runs it; the capture file
stays as it is.

**Why this priority**: development tooling; captures of real problems are costly to make again.

**Independent Test**: run the test bench on a capture of a former structure version and check that
it runs and that the file is unchanged.

**Acceptance Scenarios**:

1. **Given** a capture of a former structure version, **When** the test bench reads it, **Then** it is
   migrated in memory with the same steps as the game, and the file is unchanged.
2. **Given** a capture of a newer structure version than the bench's, **When** the bench reads it,
   **Then** it refuses it with a message giving both versions.
3. **Given** a player who makes a new capture, **When** a capture of that character already exists,
   **Then** the new one replaces it; the captures of the other characters are kept.

---

### Edge Cases

- Data partly in one structure and partly in another (a former erase or a crash): each set of data
  is versioned and migrated on its own.
- A failure in a later step after earlier steps succeeded: nothing is changed at all (steps work on a
  copy that replaces the data only once every step succeeded).
- A failure again after an erase, with a copy already kept: the copy kept first is not replaced (it
  holds the oldest, untouched data).
- A character who never logged in since the update: their data is migrated with the rest, at the
  first login of any character.
- The structure version moves several times between two releases: one release may ship several
  steps; they are applied in order.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every set of saved data MUST record the structure version that produced it: the
  player's data, the quest log images, and each test bench capture.
- **FR-002**: At login, before anything reads the saved data, the addon MUST migrate every live set
  of saved data (the player's data, the quest log images) whose structure version is older than the
  current one, without any action of the player.
- **FR-003**: A migration MUST go from any former structure version to the current one, applying in
  order one step per structure change; a step only moves data forward by one version.
- **FR-004**: Saved data MUST NOT be erased because its structure changed.
- **FR-005**: Data saved before structure versions were recorded MUST be taken as the first
  structure version.
- **FR-006**: The steps MUST work on a copy that replaces the saved data only once every step
  succeeded.
- **FR-007**: When a step fails, the addon MUST keep a copy of all the live data as it was before the
  migration, disable itself, and tell the player, once, the error and the ways out described in User
  Story 2, with what each erase loses.
- **FR-008**: While the addon is disabled by a failed migration, `/fqp reset` and `/fqp reset all`
  MUST stay available and behave as when the addon works; they MUST NOT delete the kept copy.
- **FR-009**: When a version able to migrate the kept copy is installed, the addon MUST, if the
  player erased their data meanwhile, ask at login whether to get back the former data (migrated)
  in place of the current data, and MUST then delete the copy whatever the answer; without an
  erase, it MUST migrate the data and delete the copy.
- **FR-010**: When a set of saved data has a structure version newer than the addon's, the addon
  MUST leave all the data untouched, disable itself and tell the player that its newer version is
  needed.
- **FR-011**: A test bench capture MUST NOT be migrated in the saved file; the test bench MUST
  migrate a capture in memory, from its version to the current one, with the same steps as the
  game, and refuse a capture of a newer version with a message giving both versions.
- **FR-012**: The addon MUST keep at most one test bench capture per character, a new one replacing
  the previous one of the same character.
- **FR-013**: Every migration step MUST have its own test.

### Key Entities *(include if feature involves data)*

- **Set of saved data**: a part of the saved data versioned and migrated as a whole: the player's
  data (each character's settings, list and Roadbook, and what was learned in game), the quest log
  images, a test bench capture.
- **Structure version**: the number of the structure a set of data was saved in; raised by every
  change of that structure.
- **Migration step**: the conversion of a set of data from one structure version to the next.
- **Kept copy**: all the live data as it was before a failed migration, kept until a version able to
  migrate it is installed.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After an update that changes the saved data structure, 100 % of the player's data is
  found again in the new structure at the next login, with no action from the player.
- **SC-002**: Data of any former structure version since the mechanism exists reaches the current
  structure in one login.
- **SC-003**: A failed migration never changes or erases saved data; the player is told in one
  message how to get out of it, and can erase from the chat even with the addon disabled.
- **SC-004**: Every capture kept in the repository runs on the test bench whatever version made it.

## Assumptions

- The mechanism starts with the current structure as version 1 of each set, except the test bench
  captures, which keep their existing format number (2); the data saved so far carries the current
  structure.
- Players update by replacing the addon's files and logging in again; no other upgrade path exists.
- The quest log images are migrated, not rebuilt, as the player asked for every set of data.
- The new structure of the saved data itself (one record per character, tied to its game
  identifier) is a separate feature, "Saved data layout", the first real use of this mechanism.
- Erasing data at the player's request (`/fqp reset`, `/fqp reset all`) is unchanged.
