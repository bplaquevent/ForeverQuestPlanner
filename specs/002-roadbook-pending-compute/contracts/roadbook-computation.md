# Contract: Roadbook computation left pending

## Functions

- `Geo.PlanCustom(opts)` (`Custom.lua`): on success `route, nil, info` (unchanged). On failure
  `nil, err`, except when the position is unknown: `nil, err, { noPosition = true }`.
- `CP.ComputePending()` (`Roadbook.lua`, new): true when the list has quests and either the last
  computation failed for want of a position or there is no Roadbook.
- `CP.Recompute(keep, re)`: its callback reads `info`. On a `noPosition` failure it sets
  `State.computePending`, prints the error (as today) and the new message, and schedules `CP.Resume`.
  On a failure with another cause it clears `State.computePending`, so no timer retries it.
- `Geo.Recompute(cb, keepDone, re)`: clears `State.computePending` when a route is adopted.
- `CP.Resume()`: when a computation is running, it does nothing. It waits (a new try every
  `K.RESUME_RETRY` s) while in flight, in a fight, dead, with no position, or while the map is not ready.
  When `CP.ComputePending()` holds, it then calls `CP.Recompute(true)`, whether paused or followed.
  Otherwise it behaves as before.
- `CP.ScheduleResume(delay)`: only the last scheduled timer runs.
- `CP.ObjectiveClickUnsafe(button)`: when `CP.ComputePending()` holds and no computation is running, it
  calls `CP.DoTrackOn()` and returns. Otherwise it is unchanged (empty list: the window opens on the
  Roadbook tab). With no position and no Roadbook, the computation fails at once: the messages of the
  failure are told, and the window opens on the Roadbook tab (CP.DoTrackOn → CP.FocusNext →
  CP.ShowActive).
- `CP.DoEmpty()`: clears `State.computePending`.

## Player-visible behaviour

- New message, once per failed request:
  `L["The Roadbook will be computed when your position is known again."]`. In French: « Le Roadbook
  sera calculé dès que votre position sera de nouveau connue. »
- No message while waiting. When the computation runs, the usual messages appear ("Roadbook computed.",
  then the focus).
