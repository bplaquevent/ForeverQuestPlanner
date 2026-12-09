# Feature Specification: Flight point names in the Roadbook steps

**Feature Branch**: `007-flight-point-names`

**Created**: 2026-12-09

**Status**: Draft

**Input**: User description: "Utiliser les noms de points de vol d'OpenMap pour les étapes d'activation et
d'utilisation de maîtres de vol ou d'utilisation des transports (Zeppelin, bateau, ...)" (Use the flight point
names of OpenMap for the steps that activate or use flight masters, or use transports: zeppelin, boat…).
Seen in game: two steps "Activer le vol de Les Tarides" for the flight masters of La Croisée and Camp Taurajo,
and two "Activer le vol de Reflet-de-Lune" (Kaiju-Gozu capture of 2026-12-08): only the line "Talk to <npc>"
told them apart.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - An activation step names its flight point (Priority: P1)

The game names every flight point, learned or not, and the Roadbook already knows which flight point each
activation step is for; the title used the zone instead. A step that asks to activate a flight master is titled
with the name of its flight point, as the game's flight map and OpenMap's map show it in the client language
("Activer le vol de La Croisée, Les Tarides"), not with the zone the flight master stands in. Two activation
steps in the same zone get two different titles.

**Why this priority**: this is the reported defect: the player cannot tell two steps of the same zone apart
from their title, in the steps panel, on the map and on the Objective button.

**Independent Test**: with the game faked, a Roadbook with two activation steps of two flight points of the
same zone: each title holds its own flight point's name, and the two titles differ.

**Acceptance Scenarios**:

1. **Given** two flight masters of Les Tarides to activate (La Croisée and Camp Taurajo), **When** the Roadbook
   is computed, **Then** their steps are titled "Activer le vol de La Croisée, Les Tarides" and "Activer le vol
   de Camp Taurajo, Les Tarides" (the game's names of the two flight points).
2. **Given** one flight master to activate, alone in its zone, **When** the Roadbook is computed, **Then** its
   step is titled with its flight point's name too (one rule for every activation step).
3. **Given** an activation step, **When** it is shown in the steps panel, on the map pins and on the Objective
   button, **Then** the same title is shown everywhere, with the line "Talk to <npc>" as today.

---

### User Story 2 - Flight and transport steps keep the names of the flight points (Priority: P2)

The steps that take a flight already name their departure and arrival by the flight points' names; the steps
that take a boat or a zeppelin name each dock by the town of the nearest flight point. This stays so, and the
activation steps now use the same names as the flight steps for the same flight point.

**Why this priority**: the request covers them, and they already behave so: they are kept, with tests, so that
the three kinds of steps name one flight point in one way.

**Independent Test**: with the game faked: a flight step names its two flight points by their names; a boat
step names its docks by the town of their nearest flight point; an activation step and a flight step at the
same flight point show the same name.

**Acceptance Scenarios**:

1. **Given** a route that flies from La Croisée to Camp Taurajo, **When** the Roadbook is computed, **Then** the
   flight step reads "Prendre le vol : La Croisée, Les Tarides -> Camp Taurajo, Les Tarides".
2. **Given** a route that takes the zeppelin from Orgrimmar, **When** the Roadbook is computed, **Then** the
   departure dock is named "Orgrimmar" (the town part of the nearest flight point's name).
3. **Given** a dock with no flight point near it, **When** the Roadbook is computed, **Then** the dock is named
   by its zone, else by the line's name (as today).

### Edge Cases

- The game gives no name for the flight point (client without the list, or a node on neither continent's
  list): the name is OpenMap's name of that same flight point (English, unless OpenMap's map has already
  written the game's name over it), as for the flight steps today.
- An activation step whose flight point has no name at all: its title names the zone and the flight master
  ("Activer le vol de Les Tarides (Devrak)"), so two such steps still differ.
- A Roadbook saved before this change keeps the titles it was saved with until it is computed again (titles are
  saved with the steps; nothing is migrated).
- A class flight point (Nighthaven) is never activated (spec 006): no title to give.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The title of a step that activates a flight master MUST name its flight point by the flight
  point's name, the one the flight steps use (FR-003).
- **FR-002**: The name of an activation step's flight point MUST be, in this order: the game's name in the
  client language, else OpenMap's name of that flight point, else the zone together with the flight master's
  name. The zone alone MUST NOT name an activation step.
- **FR-003**: The steps that take a flight MUST keep naming their departure and arrival by the flight points'
  names: the game's name, else OpenMap's (the first two levels of FR-002, as today).
- **FR-004**: The steps that take a boat, a zeppelin or an airship MUST keep naming each dock by the town of the
  nearest flight point within the current distance, else its zone, else the line's name.
- **FR-005**: The name of a flight point MUST be the game's own name in the client language, else OpenMap's name
  of that flight point, given to every kind of step by one function; never from a hand-written list nor from an
  extraction of the client's files (constitution, Game Data and Dependencies). The zone and flight master
  fallback of FR-002 belongs to the activation step.
- **FR-006**: The routes MUST NOT change: only titles change.

### Key Entities

- **Flight point**: a flight node of OpenMap's data, named by the game's flight map in the client language
  ("La Croisée, Les Tarides"), else by OpenMap's name of the node, else by its zone and flight master.
- **Activation step**: a Roadbook step "activate the flight of <flight point>" tied to one flight node and its
  flight master.
- **Dock**: an end of a boat, zeppelin or airship line, named after the town of its nearest flight point.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The saved cases keep their routes (`tools/bench_compare.sh`: 0 differences): only titles change.
- **SC-002**: Every acceptance scenario of User Stories 1 and 2 has its automated test, and `tools/test.sh`
  passes.
- **SC-003**: In game, a Roadbook with the two flight masters of Les Tarides to activate shows two titles naming
  La Croisée and Camp Taurajo, in the panel and on the Objective button.

## Assumptions

- The activation title uses the full name of the flight point ("La Croisée, Les Tarides"), as the flight steps
  do; the docks keep the town part only ("Orgrimmar"), as today.
- The game's list of flight points gives every flight point of both continents, known or not, in the client
  language (the names OpenMap's map shows for unknown flight points: OpenMap reads the same list and writes
  them over its own English names). On WoW Forever the list works, so the fallbacks of FR-002 are not expected
  to show in practice.
- The links between flight points and their lengths come from OpenMap: the game gives them only for the
  flight map open at a flight master, never for flight points not learned yet.
- Out of scope: renaming the titles of saved Roadbooks without a new computation; other titles of steps.
