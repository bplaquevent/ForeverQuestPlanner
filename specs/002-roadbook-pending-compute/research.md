# Research: Roadbook computation left pending

## R1. When to run the pending computation again

**Decision**: reuse `CP.Resume`, the wait already done at login. Each try checks for a position, a
computation running, flight, fight or death, and the map ready (`GeoReady`), and tries again `K.RESUME_RETRY` seconds later. A failure
for want of a position schedules it.

**Rationale**: the position may still be unknown right after a zone event, because the map is not loaded
yet. Any trigger therefore needs this retry, and `CP.Resume` already does it. Login and leaving an
instance become one case (FR-002, FR-005).

| Alternative | II | VI | VII | VIII | XI | Verdict |
|---|---|---|---|---|---|---|
| A. `CP.Resume` scheduled on failure (chosen) | ✓ | ✓ one place decides | ✓ one wait loop | ✓ | ✓ login pattern | kept |
| B. `ZONE_CHANGED_NEW_AREA` / `PLAYER_ENTERING_WORLD` handler | ✓ | ✓ | ✗ needs its own delay and retry (the position is not ready at the event): a second wait loop | ✗ | ~ | rejected |
| C. Check in the 3 s ticker (`CP.NearbyCheck`) | ✓ | ✗ mixes "steps on the spot" with computing | ✓ | ~ polls the whole session | ✗ | rejected |

## R2. Knowing that the failure came from the position

**Decision**: `Geo.PlanCustom` returns `nil, err, { noPosition = true }`. The third value already reaches
the callbacks (`Geo.RunSliced` passes every result; `Geo.RequestPlan` and `Geo.Recompute` pass `info`).

| Alternative | VI | VII | VIII | Verdict |
|---|---|---|---|---|
| a. Failure info from the computation (chosen) | ✓ the cause is stated where it is known | ✓ | ✓ one field | kept |
| b. `PlayerPos()` checked when the failure arrives | ✗ guesses the cause | ✓ | ✓ | rejected: the position may come back between the check and the result, and a failure for another reason inside an instance would be retried |
| c. Compare `err` with the translated text | ✗ | ✗ the message becomes a key | ✓ | rejected: breaks if the text changes |

## R3. Where the pending state lives

**Decision**: `State.computePending` (session), plus a derived fact: a list with quests and no Roadbook
(`not Geo.HasRoadbook()`). `CP.ComputePending()` is the only rule.

**Rationale**: the spec's assumption holds. After a reload, a list with quests and no saved Roadbook is
enough to know a computation is due. A list with a saved Roadbook is computed again by the login resume
anyway (`CP.Replan`). There is no saved field, so no migration is needed.

| Alternative | VII | VIII | Saved Data Migrations | Verdict |
|---|---|---|---|---|
| Session flag + derived fact (chosen) | ✓ | ✓ | no change | kept |
| Saved flag in `Settings()` | ✓ | ✗ | needs a step and its test | rejected: nothing more is known |

## R4. The Objective button

**Decision**: when `CP.ComputePending()` holds and no computation is running, the click calls
`CP.DoTrackOn()`. It lifts the pause, then either runs `CP.Recompute(true)` (no Roadbook) or
`CP.Replan` (a former Roadbook), and follows the result. When the list is empty or nothing is pending,
the click is unchanged.

**Rationale**: `CP.DoTrackOn` is already the "turn the tracking on" action of the steps panel's box
(practice XI, DRY). The spec's assumption says a click is an explicit request that turns the tracking
on.

## R5. One timer at a time

**Decision**: `CP.ScheduleResume` keeps a token (`CP.resumeToken`). A newer schedule replaces the older
one, so several failures in a row inside an instance leave a single waiting timer.

**Rationale**: the same pattern as `State.customToken` in `Geo.CustomChanged`. It meets the edge case
"only one computation runs".
