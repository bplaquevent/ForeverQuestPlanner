# Forever Quest Planner Constitution

Forever Quest Planner is a World of Warcraft addon for the Forever server (client 1.60.1,
Interface 16001, Classic-era API, Lua 5.1). This constitution is self-contained: it is the
complete set of rules of the project. It refers only to files version-controlled in this
repository, by relative path; external norms are named as sources and what they impose on the
project is written here.

## Core Principles

### I. Security Recommendations (OWASP)

Where an OWASP Cheat Sheet exists for the point at hand, its recommendations MUST be applied.

- Rationale: proven, maintained security guidance beats local invention.
- How to apply: before deciding on input handling, data exposure, external tools or supply
  chain, look for the matching OWASP Cheat Sheet and state which one was followed. Example: the
  test environment pins every tool to an exact version and runs without privileges or network,
  after the OWASP Docker Security Cheat Sheet (`tools/docker/Dockerfile`, `tools/test.sh`).

### II. Platform Official Documentation

Decisions MUST follow the official documentation and good practices of the platform the code
runs on: the World of Warcraft client API (Classic-era) and the documented APIs of the
dependencies QuestieDB and OpenMap. The solution documented for the case is preferred. Forums,
comments and other user reports MUST NOT be the basis of a decision.

- Rationale: documented behaviour is stable and checkable; user reports are not.
- How to apply: cite the official source of an API or practice a decision relies on.

### III. Language Official Documentation

Code MUST follow the official documentation and good practices of Lua 5.1 (the Lua 5.1
Reference Manual), never forum answers or user comments.

- Rationale: the game embeds Lua 5.1; features of later versions are absent.
- How to apply: no feature of a later Lua version (`goto`, integer division, bitwise operators…).
  A function holds at most 200 local variables and 60 upvalues.

### IV. Protocols and Concepts

The specifications and good practices of the protocols and concepts handled MUST be respected
(for example semantic versioning, Conventional Commits, Markdown, Git, the addon `.toc`
format).

- Rationale: interoperability and predictable tooling.
- How to apply: read the specification of a format before writing or parsing it.

### V. Reusable Components

Before writing code, check whether an existing library, addon, package or script meets the
requirement. A candidate MUST be studied architecturally as if it were our own code, and its
reliability assessed: security, longevity, activity, popularity.

- Rationale: proven components lower cost and risk only when they are understood.
- How to apply: present the candidates and their assessment. Example: busted, luacov and
  luacheck were chosen for tests and checks after a survey of popular addons; spec-kit was
  adopted after reading the code it installs.

### VI. SOLID

The SOLID principles MUST be applied where relevant.

- Rationale: units with one reason to change can be tested and corrected alone.
- How to apply: state in a plan which principle shaped a unit, and why a relevant one was set
  aside.

### VII. DRY

There MUST be no duplication of code or business logic anywhere in the system: each piece of
knowledge or rule has a single, clear representation.

- Rationale: two copies drift apart and give two answers.
- How to apply: before adding a function, a constant or a rule, search for an existing one.
  Example: the only list of the addon's files is `ForeverQuestPlanner.toc`, read by the game,
  the test bench and the tests.

### VIII. KISS

The simplest solution that meets the requirements MUST be chosen: essential, low regression
risk, easy to maintain, without breaking any other principle.

- How to apply: any added complexity is justified against a simpler alternative in the plan.

### IX. Light Hexagonal Architecture

Business logic MUST NOT depend on infrastructure. No systematic response DTOs, and no
questioning of the platform's standard practices. Interfaces exist only for what leaves the
process or is not deterministic (persistence, external APIs, clock, randomness…); an internal
service with a single implementation MUST NOT get an interface.

- Rationale: business rules testable without the game, with no needless indirection.
- How to apply: example: the Roadbook solver `Solver.lua` uses no game API, so the test bench
  `tools/bench.lua` runs it outside the game.

### X. Known Architectures

Designs SHOULD take inspiration from proven examples meeting the same need, and name them.

- Rationale: known patterns carry known trade-offs.
- How to apply: examples of the kind meant: an impossible password to disable a UNIX account;
  the UNIX permission model.

### XI. Project Practices

The architecture already used for similar features MUST be reused when it complies with the
principles above.

- Rationale: consistency lowers the cost of reading and changing the code.
- How to apply: look for the closest existing feature (file table of `CLAUDE.md`) and follow its
  structure, or state why it does not comply.

## Project Constraints

### Dependencies

- QuestieDB (quest data, NPC and object spawns, chains) and OpenMap (map, flight network) are
  required dependencies (`## Dependencies` in `ForeverQuestPlanner.toc`). Their data and
  functions MUST be called directly, never copied, and no code path may work without them.
  OpenMap is reached only through `OpenMapLink.lua` (`ns.OM`).
- Code of other addons MUST NOT be copied; only their features may inspire ours.
- Rationale: the addon benefits from the dependencies' updates without changing.

### Game Data

- No new hand-written list or list row of game data (zones, quests, NPCs, words…): take it from
  the game or the dependencies, or learn it in game. The existing lists in `Data/` and in some
  code predate this rule; they are audited one by one and nothing is removed from them without
  the maintainer's agreement.
- Input data is corrected or completed, never special-cased in game code: no condition on one
  line, zone, NPC or quest. One function per kind of data reads the source's own value first,
  then the supplement of `Data/Supplements.lua` (with a comment citing its source), then a
  default. When the source gives the value itself, the supplement row is deleted and no code
  changes.

### Saved Data Migrations

- Every change of the structure of the saved data MUST come with a numbered migration step.
  The steps apply in order, forward only, when the saved data is loaded and before anything
  reads it. Each step has its test.
- Saved data MUST NOT be erased because its form changed.
- The migration mechanism (where the steps live, how versions are recorded, edge cases) is
  defined by its own specification, `specs/001-saved-data-migrations/spec.md`.

### Code Rules

- Each file starts with `local _, ns = ...` and imports what it uses (`local A, B = ns.A, ns.B`);
  it ends with `-- Shared with the next files.` followed by `ns.X = X` for the locals other files
  use. A file imports only from files loaded before it (`ForeverQuestPlanner.toc` order); a call
  to a later file goes through `ns.Name()` at run time. An import or export line is never wrapped:
  a line too long is split into several whole statements. A local that is reassigned later is
  never exported: mutable values read by several files live in the `State` table
  (`Core.lua`).
  `tools/check_imports.lua` checks the imports.
- Errors are never dropped: the addon's own functions and the dependencies' are called through
  `ns.Guard` (`Core.lua`). Bare `pcall` is for game calls expected to fail, and for a call that
  tells its own message.
- No luacheck rule is disabled (no `ignore`, no limit switched off, no inline directive): the code
  is made to comply with `.luacheckrc`. Lines are 120 characters at most.
- Every user-visible string goes through `L["English text"]` (`Locales/Locales.lua`) and gets its
  translation in every supported language (`Locales/`).

### Language

Code, comments, `L["…"]` keys, commit messages, this constitution and the specification
artifacts (`specs/`) are written in English.

## Development Workflow and Quality Gates

- **Specification first**: a feature is specified, then planned, then broken into tasks, then
  implemented (spec-kit artifacts in `specs/`). The maintainer validates the specification
  before it is planned, and the plan with its tasks before they are implemented. When the work
  needs a decision that no validated artifact records, it stops until the maintainer takes it.
- **Decisions justified**: every proposed decision states its compliance with this constitution
  and the principles that led to it. When there is a choice, the alternatives are presented with,
  for each, its compliance and deviations against each principle (an alternatives × principles
  table).
- **Tests**: a change of the game logic comes with its test in `tests/test_*.lua` (the game faked
  by `tests/harness.lua`; a test replaces a name of `ns` between two files, never the code's
  text); busted specs live in `tests/**/*_spec.lua`.
- **Checks**: `tools/test.sh` runs every check and test in the pinned Docker image of
  `tools/docker/`. It MUST pass before a commit.
- **Versions and docs**: `main` holds what players get; each merge into `main` is a release.
  Its last commit on the branch bumps `## Version` in `ForeverQuestPlanner.toc` once, after
  semantic versioning, by the strongest commit type of the branch; a branch of other types only
  (`docs`, `test`, `ci`, `build`, `chore`, `refactor`…) bumps nothing. While the major number is
  0 (initial development, before the first public release): the minor number for a breaking
  change (a command, setting or feature removed, or changed in a way the player must adapt to)
  or a `feat`, the patch number for a `fix` or `perf`. The maintainer sets 1.0.0 at the first
  public release; from then on: the major number for a breaking change, the minor number for a
  `feat`, the patch number for a `fix` or `perf`. The merge commit is tagged `vX.Y.Z`
  (annotated). The numbers used before 0.1.0 were internal and never released. A build
  installed in game for a test carries its commit as build metadata (`X.Y.Z+<commit>`), added
  by `tools/install.sh` to the installed copy only. `README.md` is updated when a feature or
  command changes.
- **Git**: work happens on a branch started from `main`, never directly on `main`: one branch
  per spec-kit feature, named as its directory (`specs/NNN-short-name`), merged into `main`
  with `--no-ff` once `tools/test.sh` passes and the maintainer checked it in game. Commit
  messages follow Conventional Commits 1.0.0:
  - header `type(scope): description`, then a blank line and a short body explaining why, then
    the footers after a blank line;
  - type: `feat` (a feature for the player), `fix` (a defect corrected), or one of `build`,
    `chore`, `ci`, `docs`, `perf`, `refactor`, `revert`, `style`, `test`;
  - scope: optional, a lowercase noun naming the area changed (`roadbook`, `saved-data`,
    `solver`…), left out when the change spans the project;
  - a breaking change is marked by `!` before the colon and a `BREAKING CHANGE:` footer saying
    what changes for the player;
  - a commit that settles a GitHub issue has the footer `Fixes #n`;
  - a version bump is `chore(release): X.Y.Z`; merge commits keep Git's `Merge <branch>`.
  Commits made before version 1.1.0 of this constitution keep their former form.
- **Issues**: GitHub issues are public; they are opened, commented on or closed only when the
  maintainer asks.

## Governance

- This constitution supersedes every other practice document of the project. `CLAUDE.md` is the
  technical guide (files, loading order, tools) and imports this file; it MUST NOT restate or
  contradict these rules.
- References: this file refers only to files version-controlled in this repository, by relative
  path, so that every working copy holds the complete rules. `tools/check_constitution.lua`
  checks the links and imports of this file and of `CLAUDE.md`.
- Amendments require the maintainer's approval, are made with `/speckit-constitution`, and bump
  the version: MAJOR for a removed or redefined principle, MINOR for an added principle or section
  or materially expanded guidance, PATCH for clarifications and wording. A transition clause is
  removed by a PATCH amendment as soon as it has no object.
- Compliance: every specification and plan is checked against this constitution (the
  "Constitution Check" of the plan); a deviation is recorded with its justification in the plan's
  complexity tracking, or the plan is changed.

**Version**: 1.2.0 | **Ratified**: 2026-12-03 | **Last Amended**: 2026-12-04
