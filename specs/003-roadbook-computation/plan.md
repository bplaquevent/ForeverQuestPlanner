# Implementation Plan: Roadbook computation

**Branch**: `003-roadbook-computation` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-roadbook-computation/spec.md`

## Summary

Characterisation checks of the Roadbook computation of version 0.1.1: one `describe` per functional
requirement of the specification, labelled `[OQ-xxx]` or `[KD-xxx]` when the behaviour it pins is under
an open question or a known defect. A coverage spec proves that every requirement has its check. The
game code does not change: the bench comparison with `main` shows no difference.

## Technical Context

**Language/Version**: Lua 5.1

**Primary Dependencies**: busted, luacov, luacheck (pinned versions in the test image `tools/docker/`)

**Storage**: N/A

**Testing**: busted specs under `tests/computation/`; the game faked by `tests/harness.lua`; run by
`tools/test.sh`

**Target Platform**: the Docker test image (`tools/test.sh`)

**Project Type**: World of Warcraft addon

**Performance Goals**: the new specs add little to `tools/test.sh`: searches are bounded by a number of
evaluations, never by the 30 s game limit

**Constraints**: lines of 120 characters at most; no luacheck directive; English; no game code change

**Scale/Scope**: about 50 describes in 11 spec files and one helper module

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle or rule | Status |
|---|---|
| I. OWASP | N/A: no input handling, data exposure or tool added |
| II. Platform documentation | busted's documented API; game APIs only faked |
| III. Lua 5.1 | the specs run on Lua 5.1 (checked by `tests/tools/environment_spec.lua`) |
| IV. Protocols | Markdown; Conventional Commits `test(computation): …`, `docs(spec): …`; no version bump (test and docs only) |
| V. Reusable components | busted, already adopted (research R1) |
| VI. SOLID | N/A: no production unit changes |
| VII. DRY | one helper module; constants read from the code (R3); the spec is the one list of requirements (R2) |
| VIII. KISS | one describe per requirement, at the lowest level that reaches it (R4) |
| IX. Light hexagonal | N/A: no production code |
| X. Known architectures | requirement traceability (R2) |
| XI. Project practices | `.busted`: new tests are specs; `tools/check_solver.lua` static check as model for R2 |
| Tests / Checks gates | this feature is the tests; `tools/test.sh` must pass |
| Git | branch `003-roadbook-computation` from `main` |

Result: PASS before and after design; no complexity tracking.

## Project Structure

### Documentation (this feature)

```text
specs/003-roadbook-computation/
├── spec.md
├── plan.md              # This file
├── research.md          # Decisions and the requirement → code → check table
├── data-model.md        # The fixtures the checks build
├── quickstart.md        # How to run and validate the checks
├── contracts/
│   └── requirement-checks.md
├── checklists/
│   └── requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
tests/computation/
├── support.lua          # shared: Solver loader, harness session with the fakes, problem builder with
│                        # the addon's constants, list/step/point builders
├── coverage_spec.lua    # every FR of spec.md has its describe (R2)
├── start_spec.lua       # FR-001..004
├── contents_spec.lua    # FR-005..010
├── objectives_spec.lua  # FR-011..019
├── travel_spec.lua      # FR-020..026
├── time_spec.lua        # FR-027..030
├── xp_spec.lua          # FR-031..034
├── order_spec.lua       # FR-035..041
├── recall_spec.lua      # FR-042..045
├── search_spec.lua      # FR-046..048
└── after_spec.lua       # FR-049..050
```

**Structure Decision**: `support.lua` does not end in `_spec`, so busted does not run it; the specs load
it with `dofile`. The existing checks stay where they are; a describe may cite one
(`-- also tests/test_x.lua: "…"`) and pin what it leaves weak.

## Complexity Tracking

None.
