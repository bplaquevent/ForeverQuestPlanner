# Data Model: Roadbook computation left pending

## Pending computation

Derived, not saved: `CP.ComputePending()` =
`#Geo.CustomList() > 0 and (State.computePending == true or not Geo.HasRoadbook())`.

| Field | Where | Meaning |
|---|---|---|
| `State.computePending` | session (`State`, `Core.lua`) | the last computation of the list failed for want of a position |
| failure info `noPosition` | third result of `Geo.PlanCustom` on failure | the cause of the failure (no other field) |
| `CP.resumeToken` | session | the only `CP.Resume` timer still valid |

## Transitions

| From | Event | To | Effect |
|---|---|---|---|
| not pending | computation fails, `info.noPosition` | pending | message once (FR-006), `CP.ScheduleResume(K.RESUME_RETRY)` |
| pending | `CP.Resume` with no position, or busy | pending | silent new try in `K.RESUME_RETRY` s |
| pending | `CP.Resume` with a position | computing | `CP.Recompute(true)` (steps done kept) |
| pending | Objective button click | computing | `CP.DoTrackOn()` (pause lifted) |
| computing | success (`Geo.Recompute` adopts the route) | not pending | followed unless paused (unchanged rule) |
| computing | failure, position again | pending | as the first row |
| computing | failure, other cause | not pending if a Roadbook exists; otherwise pending only for the next login or click (no timer) | message unchanged |
| any | list emptied, or "Empty" (`CP.DoEmpty`) | not pending | flag cleared; nothing computed |
