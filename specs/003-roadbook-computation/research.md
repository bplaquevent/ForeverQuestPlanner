# Research: Roadbook computation checks

## R1. Where the checks live

- **Decision**: busted specs `tests/computation/<section>_spec.lua`, one per section of the
  specification, with a shared helper module `tests/computation/support.lua`.
- **Rationale**: `.busted` says the new tests are specs and the former `tests/test_*.lua` keep their own
  checker (XI); busted is already adopted (V); one helper module instead of helpers copied per file (VII).
- **Alternatives considered**:

| Principle | A. busted specs + `support.lua` (chosen) | B. new `tests/test_*.lua` | C. bench routes only |
|---|---|---|---|
| II/III official docs | ✓ busted documented API | ✓ | ✓ |
| V reusable components | ✓ busted already adopted | ~ own checker | ✓ |
| VII DRY | ✓ one helper module, constants from the code | ✗ helpers copied per file | ✓ |
| VIII KISS | ✓ one describe per FR | ✓ | ✓ simplest, but fails SC-002 |
| XI project practices | ✓ `.busted` | ✗ the former form | ✗ |
| SC-002 | ✓ | ✓ | ✗ no value pinned |

## R2. Proof that every requirement has its check

- **Decision**: `tests/computation/coverage_spec.lua` reads the `**FR-0xx**` ids of `spec.md` and fails
  for any without a `describe("FR-0xx …")` in `tests/computation/*_spec.lua`.
- **Rationale**: the specification stays the one list of requirements (VII); requirement traceability
  (X); same idea as the static check of `tools/check_solver.lua` (XI).
- **Alternatives considered**: a table in this file only: a second list that drifts (✗ VII).

## R3. Constants of the solver-level checks

- **Decision**: `P.k` comes from the addon's own `ns.Problem.Constants` (harness session); expected
  values come from the specification.
- **Rationale**: one source per constant (VII); a constant changed breaks the pinned value (SC-002).
- **Alternatives considered**: constants written again in the tests, as `tests/test_solver.lua` does:
  copies (✗ VII), and a changed constant leaves the test passing (✗ SC-002).

## R4. Test level per requirement

- (a) a direct call of `Solver.lua` on a hand-made problem;
- (b) an addon function with the game faked through `H.session` hooks;
- (c) the bench on a saved case.

Each requirement is checked at the lowest level that reaches its behaviour; (c) serves only SC-003
(`tools/bench_compare.sh`).

## R5. Determinism

The random seed is fixed in the code (12345). With `S.clock` nil, only evaluations count, so two
`S.Optimize(P, "custom", { maxEvals = n })` on copies of one problem give equal routes.

## R6. The harness inside busted

- `H.session` and `H.files` are safe; `H.checker` is never used (its `finish()` calls `os.exit`).
- The locale is frFR: messages are compared through `ns.L[…]`.
- Every API not faked is a Mock (arithmetic on it raises), so each fake is explicit.
- `.luacov` includes `^Solver/` only: these specs do not change the coverage check.

## R7. Specification corrections

Made before planning, the code being the reference:

| Spec | Correction | Code |
|---|---|---|
| US1-4 | the service step first; a flight master within 500 yd may follow | `Solver.lua` `S.AddNearbyFlightMasters` (1815-1817) |
| Edge case | an unknown bind point gets a destination once the route binds at an inn | `Solver.lua` 577, 721, 1699-1700 |
| FR-013 | a source item is left out once no remaining objective needs it | `Geo.lua` 1142 |
| FR-024 | at most 400 spawns per monster, over all its zones | `Planner.lua` 279, 302 |
| FR-029 | escort on the turn-in only with no objective step and no profession step | `Planner.lua` 459 |
| FR-041 | objective level: character level + 2, or − 2 for an elite quest; never with elites turned off | `Roadbook.lua` 500, `Planner.lua` 625 |
| FR-044, FR-045 | the start counts as a step | `Solver.lua` 1705, 1815 |
| FR-048 | 60 s of processor time on the bench | `tools/bench.lua` 285 |
| FR-025 | every step has a position; only `S.Route` accepts a missing point | `Solver.lua` 425 |

## R8. Coverage of the former inventory (SC-004)

- **Decision**: one table, below, gives for each of the 132 rule ids of the former inventory
  `docs/solver-rules.md` where spec 003 covers it, or why it is out of scope or no longer in the code.
- **Rationale**: a one-off proof, checked by T060 before the inventory is deleted (T061). The one rule the spec missed
  (XP-11) was added to FR-032 with OQ-025; the four `[!]` verdicts on unreachable code (P-01, P-02, P-06, P-07) are kept
  in the spec's Assumptions.
- **Alternatives considered**: a test reading the inventory: it would break when the inventory is deleted.

| Rule id | Rule in a few words | Where in spec 003 | Note |
|---|---|---|---|
| P-01 | Duration goal: tie-break 0.001 × time | out of scope: duration/level goals | [!] verdict kept in the spec's Assumptions (`Solver.lua:684,693` unreachable) |
| P-02 | Duration goal: route can exceed the duration | out of scope: duration/level goals | [!] verdict kept in the spec's Assumptions. The "final flight masters even if worse" part is echoed by OQ-007 |
| P-03 | Danger not checked on pieces ≤ 300 yd | KD-001 (FR-022) | |
| P-04 | One dangerous point → whole walk × 1.5 | OQ-001 (FR-022) | |
| P-05 | Required level not checked inside dungeon visit | KD-002 (FR-040) | |
| P-06 | Automatic pre-ranking ignores required level, top 25 | out of scope: automatic choice of quests | [!] verdict kept in the spec's Assumptions (`Solver.lua:1070-1126` unreachable) |
| P-07 | Duration construction counts XP after the limit | out of scope: duration/level goals | [!] verdict kept in the spec's Assumptions |
| P-08 | Escort time on straight distance vs leg × 1.35 | KD-003 (FR-029) | |
| P-09 | Fixed objectives: nearest-first order, frozen | OQ-002 (FR-036) | |
| P-10 | Purchase is a fixed objective | OQ-003 (FR-036) | |
| P-11 | Dungeon monster XP = quest XP, no rested bonus, entry level | OQ-004 (FR-034) | |
| P-12 | Low-level filter not applied to unlocked follow-ups | removed from the code | Candidate filters deleted in f1024b7 (no match for `Followers`/`FollowUpIds`) |
| P-13 | Loot objective: level and elite from first source, rate averaged | OQ-005 (FR-015, FR-016) | |
| XP-01 | Gray level formula | FR-031 | |
| XP-02 | Base N×5+45 | FR-031 | |
| XP-03 | Higher monster × (1+0.05·min(gap,4)) | FR-031 | |
| XP-04 | Lower monster × (1−gap/ZD), ZD table | FR-031 | Full ZD table stated in FR-031 (`Solver.lua:33-35`) |
| XP-05 | Elite ×2, floor, ≥ 0 | FR-031 | |
| XP-06 | Objective XP = kills × mob XP at current level | FR-031, FR-034 | |
| XP-07 | Quest XP multiplier by level gap | FR-032, US4.2 | |
| XP-08 | Rounding 5/10/25/50 | FR-032 | |
| XP-09 | No level/base → 0; max level → 0 | FR-032 (max level) | The "no level/base" case: FR-032, OQ-025 (XP-11) |
| XP-10 | Scaling on the game's XP | FR-032 | |
| XP-11 | Formula 0 → game value at any level; no quest level → step value | FR-032, OQ-025 | `Solver.lua:475,478-479` |
| XP-12 | Level-up loop, XP carried over | FR-033, FR-034, Edge case (max level) | Carry-over stated in FR-033 |
| XP-13 | Thresholds: game then scaled Classic table | FR-033 | |
| XP-14 | Dungeon visit = sum of members | FR-034 | |
| DEP-01 | Straight distance, no walk between continents | FR-020 | |
| DEP-02 | Cases where the walk stays straight | FR-020 | |
| DEP-03 | Shortest way through passes | FR-020 | |
| DEP-04 | ×1.35 / ×1.2 | FR-020 | |
| DEP-05 | Time = length / speed | FR-020 | |
| DEP-06 | Speed max(7, mounted) | FR-021, OQ-023 | |
| DEP-07 | Danger sampled on pieces > 300 yd | FR-022, KD-001 | |
| DEP-08 | > N+2 → whole walk ×1.5, transport walks too | FR-022, OQ-001 | |
| DEP-09 | Network nodes: known flight points + docks | FR-023 | |
| DEP-10 | Flight via known points, len/30+30 | FR-023, US2.3 | |
| DEP-11 | Line 180 s, one way | FR-023 | |
| DEP-12 | Best of walk/flight/line, chained (Floyd-Warshall) | FR-023 ("combine freely") | |
| DEP-13 | Faction of lines and docks | FR-023 | |
| DEP-14 | Flight point usable by faction and class | FR-023, Edge case (unknown faction) | |
| DEP-15 | Dock merge 60 yd | FR-023 | |
| DEP-16 | 3 nearest hubs at each end | FR-025 | |
| DEP-17 | No way → 480 s flat | FR-025, Edge case | |
| DEP-18 | Step without position → 0 travel | FR-025, Edge case | |
| DEP-19 | Skipped transport banned on first leg | FR-026 | |
| SIM-01 | Starting state | FR-001, FR-003, FR-033, FR-034, FR-042, FR-043 | Implicit, spread over several FRs |
| SIM-02 | Step time = travel or cast + on-spot (+ wait) | FR-025, FR-027–FR-030, FR-042 | Implicit |
| SIM-03 | Pick-up below required level = infraction, not in dungeon | FR-040, KD-002 | |
| SIM-04 | Teleport not ready: wait added + infraction | FR-042 | The wait added to the time stated in FR-042 (`Solver.lua:553-557`) |
| SIM-05 | Cooldown after cast; shared reagent charges | FR-042 | |
| SIM-06 | Activated flight point usable next leg; bind changes hearth | FR-044, FR-045 | |
| SIM-07 | Rested bonus on objective steps only | FR-034, OQ-006 | |
| SIM-08 | XP at the level before the step | FR-034 | |
| SIM-09 | Level goal: reach time | out of scope: duration/level goals | |
| TEL-01 | Hearth 30/3600 s + class teleports, settings | FR-042 | |
| TEL-02 | Gain definition | FR-042, US2.4 | |
| TEL-03 | Minimum gain 120 s | FR-042 | |
| TEL-04 | No teleport before a glued step | FR-042, FR-037 | |
| TEL-05 | Allocation: biggest gains first, readiness, charges, spacing | FR-042 | |
| TEL-06 | Re-simulate, drop impossible ones, 4 passes | FR-042 | |
| TEL-07 | Bind 20 s | FR-027 | |
| TEL-08 | Bind point / arrival guessed | FR-043, Edge case (unknown bind) | |
| BUT-01 | Default 7200 s; level ≥ N+1 | out of scope: duration/level goals | `Solver.lua:652-654` |
| BUT-02 | Hard infraction 10¹² + count | FR-042 ("worse than any route without") | The candidate part is out of scope |
| BUT-03 | List pick-up below level = soft penalty | FR-040, FR-046, OQ-008 | |
| BUT-04 | Duration value | out of scope: duration/level goals | |
| BUT-05 | Level reached value | out of scope: duration/level goals | |
| BUT-06 | Level not reached value | out of scope: duration/level goals | |
| BUT-07 | List: time + 3600 per infraction, no XP | FR-046, US6.2 | |
| BUT-08 | Keep only if better by > 10⁻⁶ | FR-046 | |
| BUT-09 | Level goal capped at 40 h | out of scope: duration/level goals | `K.LEVEL_PLAN_MAX_TIME` removed in f1024b7; only `Solver.lua:1451` still reads `maxRouteTime`, and nothing passes it |
| BUT-10 | Chain feasibility check | out of scope: putting quests into the list | `Custom.lua:402-414`, `Solver.lua:605` |
| ORD-01 | Free vs fixed objectives | FR-036, OQ-003 | |
| ORD-02 | Fixed objectives keep their place | FR-036, FR-018, OQ-002 | |
| ORD-03 | Escort glued after pick-up / turn-in | FR-037, FR-029, OQ-021 | |
| ORD-04 | Follow-up after prerequisite turn-in (automatic) | out of scope: automatic choice of quests | `Solver.lua:1043` unreachable; list equivalent is ORD-07 |
| ORD-05 | Exclusive quests | out of scope: automatic choice of quests; OQ-010 for list quests | |
| ORD-06 | Pick-up first, turn-in last | FR-035, OQ-013 | |
| ORD-07 | Prerequisite turned in before follow-up pick-up | FR-038, OQ-012 | |
| ORD-08 | Rule closing a cycle dropped + warning; glued steps as a block | FR-039, FR-037 | |
| ORD-09 | Service shortcut first | FR-010, OQ-009 | |
| ORD-10 | Steps on the spot first | FR-041 | |
| ORD-11 | One dungeon visit, extra visit for prerequisites | FR-009 | |
| TPS-01 | Pick-up/turn-in/flight-master 10 s | FR-027 | |
| TPS-02 | Kill 30/75 s × spot factor | FR-028 | |
| TPS-03 | Loot time | FR-028 | |
| TPS-04 | Monsters per item 100/max(rate,1), 2 if unknown | FR-028 | Spec also treats rate 0 as unknown (`Geo.lua:1161`, consistent) |
| TPS-05 | Object 20 s, others 10 s | FR-028 | |
| TPS-06 | Moving giver: one 10 s step per place, ≤ 5, 150 yd | FR-006, FR-027 | |
| TPS-07 | Escort time formula | FR-029, KD-003 | |
| TPS-08 | Profession max(1, missing) × 20 s | FR-030, FR-019, OQ-024 | |
| TPS-09 | Nearest-first objective order, source item first, escort first | FR-018, OQ-016 | |
| TPS-10 | Dungeon visit 60 min | FR-027, US3.3 | |
| TPS-11 | Service 60 s | FR-010, FR-027 | |
| SPOT-01 | Spawn clustering 100 yd, ≥ 3, max 400 | FR-024 | |
| SPOT-02 | Spot factor by n, ×1.3 | FR-028 | |
| SPOT-03 | Initial spot = travel + hunting time | FR-024, OQ-016 | |
| SPOT-04 | 8 densest alternatives, skip < 30 yd, none for escort | FR-024 | |
| ENT-01 | Mob level = rounded mean | FR-015 | |
| ENT-02 | Elite ranks 1/2/3 | FR-015, OQ-019 | |
| ENT-03 | Drop rate weighted mean, source priority | FR-016, OQ-005, OQ-020 | |
| ENT-04 | At most 6 monsters / 6 objects | FR-012 | |
| ENT-05 | Purchase fallback | FR-012, OQ-018 | |
| ENT-06 | Quantity sources | FR-013, OQ-017 | |
| ENT-07 | Position sampling, dungeon entrance 400 yd | FR-014 | |
| ENT-08 | Escort detection by words | FR-017 | |
| CAN-01 | Complete log quest always a candidate | removed from the code | f1024b7 (`BuildTasks`/`TakeTask` gone) |
| CAN-02 | Other log quest filters | removed from the code | f1024b7 |
| CAN-03 | Level gap +2 / −2, elite option | removed from the code (for candidates) | The values still drive FR-041 (`Planner.lua:623-627`, `Roadbook.lua:500`), see the note on value differences |
| CAN-04 | Available quest filters | removed from the code | f1024b7 |
| CAN-05 | Unlock level / ceiling N+5 | removed from the code | `Geo.UnlockLevel`/`PlanCeiling` gone |
| CAN-06 | Unlocked follow-ups, 12 links | removed from the code | `K.MAX_FOLLOW_DEPTH` gone |
| CAN-07 | 1500 / 2000 limits | removed from the code | `K.MAX_TAKE_CANDIDATES` gone; no match for 1500 in candidate code |
| CAN-08 | Dungeon/raid/PvP exclusions | removed from the code | f1024b7 (`Geo.LeftOut` gone) |
| CAN-09 | Elite quest definition | out of scope: availability/classification of quests | Still in code (`Planner.lua:588-619`) and used by FR-041 ("elite quest"), which never defines it |
| REC-01 | 40 000 evaluations / 30 s, seed 12345 | FR-048, FR-004, OQ-015 | The "construction ≤ 50 %" share does not apply to the list (`Solver.lua:1495` ignores it) |
| REC-02 | Pre-ranking (automatic) | out of scope: automatic choice of quests | |
| REC-03 | Top 25 evaluated | out of scope: automatic choice of quests | |
| REC-04 | Greedy XP/s, 115 % | out of scope: duration/level goals | |
| REC-05 | List + goal: order whole list, 20 % | out of scope: duration/level goals | |
| REC-06 | keep / pick modes | out of scope: duration/level goals | |
| REC-07 | Pick mode greedy | out of scope: duration/level goals | |
| REC-08 | List: cheapest insertion | FR-047 (1), OQ-014, Edge case | |
| REC-09 | Local moves table (list column) | FR-047 (2) | Matches `Solver.lua:1720-1721` |
| REC-10 | Flight master tried within 2500 yd | FR-045 | |
| REC-11 | Bind tried within 500 yd, skip < 60 yd | FR-044 | |
| REC-12 | Destroy and rebuild, 30 tries, 30 % noise | FR-047 (3) | In list mode the noise is on costs only |
| REC-13 | Final flight-master pass ≤ 500 yd even if worse | FR-045, OQ-007 | |
| APR-01 | XP shown at the level reached | FR-049, OQ-006 | |
| APR-02 | Boarding steps don't change total | FR-049 | |
| APR-03 | Recompute with history: last done + new | FR-050 | |

## Requirement → code → existing check

Level: (a), (b), (c) as in R4. Existing check: exact (the value is compared), weak (a weaker property),
none.

**Short names used in the table** (paths from the repository root):
- TS = tests/test_solver.lua
- TRF = tests/test_roadbook_follow.lua
- TGD = tests/test_game_data.lua
- TNF = tests/test_near_first.lua
- TQC = tests/test_quest_counts.lua
- TCS = tests/test_computation_steps.lua
- TSK = tests/test_skill_need.lua
- TSD = tests/test_saved_data.lua
- TE = tests/test_elite.lua
- TQK = tests/test_quest_kinds.lua
- TSR = tests/test_saved_roadbook.lua
- TFM = tests/test_flight_master_point.lua
- BC = tools/bench_compare.sh with tools/bench.lua

**Fake groups** (none of these comes from tests/harness.lua, see R6):
- **QDB**: `ns.QGet` and `ns.QDB.Quest/Npc/Item/Object` replaced by an `after["QuestData.lua"]` hook.
  `Geo.areaToUi` and `Geo.parent` set. `env.C_Map.GetWorldPosFromMapPos` and `env.CreateVector2D` faked, plus
  `ns.OM.Instances`. Pattern: TGD lines 10-51.
- **QA**: an `after["QuestAnalysis.lua"]` hook for IsCompleted, IsInLog, NpcFriendly, PlayerFaction, DBXP, GiverText.
- **LOG**: `ns.LogById` hooked in QuestLog.lua, or `env.C_QuestLog.GetQuestObjectives`. `GetQuestLogRewardXP`
  is needed for Snapshot.
- **LV**: `env.UnitLevel`, `UnitXP`, `UnitXPMax`, `GetXPExhaustion`, `GetMaxPlayerLevel`.
- **POS**: `ns.PlayerPos` replaced before Roadbook.lua / Route.lua.
- **NET**: `Geo.World`/`Geo.Net` replaced by an `S.World`/`S.Network` built by hand (TGD lines 125-141).
- **WORLD**: Problem pieces replaced as in TS "3 (game side)": hooks on Route.lua and Services.lua for
  RecallSources, Innkeepers, FlightMasters, CurrentBind, CopyPoint, plus `ns.Problem.Network = no-op`.
- **TIME**: `env.debugprofilestop`, `env.C_Timer.After` capturing callbacks, `env.GetTime`.
- **SKILL**: `ns.PlayerSkills`, `ns.SkillName` (TSK).

| FR | Implementing function | Existing test (file: text, exact/weak/none) | Level | Fakes |
|---|---|---|---|---|
| 001 | Custom.lua `Geo.PlanCustom` (726-729); Roadbook.lua `CP.Recompute` (computePending, ScheduleResume), `CP.Resume` | TRF 14a "no position: the computation says so" (exact L[] text + info.noPosition); 14a "failed for want of a position: pending"; 14b "position back: computed and followed" — exact | b (done) | POS, TIME (`TRF.session()`) |
| 002 | Custom.lua `Geo.CustomList` (68-76, prunes turned-in quests); `CP.Recompute` gate (886); Problem.lua `Geo.CustomPlanSteps` (77-79, 97) | TRF 14c "empty list: the window opens" (weak, not a computation); TCS "a quest in error: unplanned…" returns nil but the error text is not checked (weak); pruning: none | b | QA (IsCompleted), LOG; Geo.CustomTask/ServiceStep replaced (TCS pattern) |
| 003 | Roadbook.lua `Geo.Recompute` (Snapshot before RequestPlan, 239-259); QuestLog.lua `LogById` | none (TRF stubs `ns.Snapshot`) | b | `ns.Snapshot` hooked before Roadbook.lua to record the order; `Geo.RequestPlan` stub |
| 004 | Planner.lua `Geo.Yield`/`RunSliced` (SLICE_MS 15, 167-229); Roadbook.lua `CP.RefuseWhileComputing` (441-445); Custom.lua `Geo.ListLocked` (445-449) | TCS "its pauses reach the game" (pauses ≥ 2, weak, 15 ms not pinned); TRF 14c "computing: nothing new" (weak, message not checked); tests/test_auto_add.lua (weak) | b | TIME (controlled debugprofilestop); `State.computing = true` |
| 005 | Planner.lua `MakeStops` (372-466); Custom.lua `Geo.CustomTask` (476-515) | TGD "escort waiting for its item: both planned, the item first" (`#stops == 4`: take, item, escort, turn-in; weak) | b (`ns.MakeStops` on a hand-made task) | `Geo.IsEscort` replaced; NET only when spots exist |
| 006 | Geo.lua `Geo.StartPlaces` (312-356), `PlaceDismissed`, `ForgetDismissedPlaces`; MakeStops 378-387 | TRF #2 "place found empty left out" (exact x 0 / 2000, order by distance included), "every place found empty: all to check again" (== 3), "saved for after a reload". The places come from a pre-filled `Geo.startPlaces`, so the 150 yd merge, x ≥ 0 and the cap of 5 are untested | b | QDB (startedBy, npc spawns, WorldPos); reset `Geo.startPlaces` |
| 007 | Geo.lua `GiverPoints`/`StartPoints`/`ItemAndGiver` (243-279); MakeStops turn-in `Nearest(t.finish, from)` (455) | none | b | QDB (+ item npcDrops) |
| 008 | `Geo.CustomTask`; `CustomPlanSteps` (87-96); `Geo.SkillNeedText` | TCS "a quest in error: unplanned, with the error" + "and told in the chat" (exact substring); the other reasons: none | b | Pre-fill `Geo.targets[id]` (QuestTargets cache, Geo.lua 943) to skip QDB; logById passed as an argument; SKILL |
| 009 | Custom.lua `Geo.GroupDungeons` + `wave` (540-593) | TQK "visit: every kind, in order", "visit dungeon"… (several tasks → `v[1]`; grouping weak); work 3600 s and waves: none | b | KindTitle/QuestKind are imported as locals, so hook before Custom.lua or reuse the TQK setup |
| 010 | Custom.lua `Geo.ServiceStep` (47-54); Problem.lua svc rules (107-121); `Pb.Custom.first`; Solver `S.ValidCustom` (1224); Services.lua `Geo.NearestService` (171-228) | TS #8 "quest next to the player inserted after the service" (mixed-goal InsertTask, weak); tests/test_service_cancel.lua (cancel only); BC `--service` "service first" (implicit). 60 s / 12 / 8: none | a (order); b (ServiceStep, NearestService) | b: `Geo.ServiceNpcs`, `Geo.FlightMasters`, NET, LV, TIME, POS |
| 011 | Geo.lua `QuestTargets` (942-1032), `AddCreditTarget` | TGD "kill credit: the monsters of the row", "kill credit with a talk icon: nothing to kill", "reputation objective: not located", "spell objective: not located" (exact `missing == 1`); objective order: none | b | QDB |
| 012 | `Geo.AddItemTarget` (906-939), `Geo.DropSources` (214-240) | TGD "too many sources: quest zone, then level" (exact ids), "few sources: QuestieDB's order", "no zone nor level", "objects: the quest's zone first" — exact; loot/object/buy kind: none | b | QDB, QA (NpcFriendly) |
| 013 | QuestTargets nums/defaultCount (1013-1023); `RemainingTargets` (1109-1153); `GameCounts` | TQC "the game's quantity" "1", "quest not loaded: default" "6", "matched by name" "9,3", "unlisted talk target kept" "2,1" — exact, pick-up side only; tests/test_objective_match.lua (matching). Count left in the log, hidden talk, source item in bags, text numbers: none | b (`ns.RemainingTargets` with hand targets) | `env.C_QuestLog`, `Geo.ItemCount` |
| 014 | `EntityPoints` (178-201), `SpawnPoint`, `DungeonEntrance` (131-168) | TGD "trigger in a dungeon: its entrance, once" (exact `#points == 1`); sampling step: none | b | QDB + `QDB.dungeonOf`/`dungeons`, `OM.Instances` |
| 015 | `Geo.MobLevel` (204-208); QuestTargets `add` (947-961) | TGD "kill credit: level of a monster located" == 7; "too many sources: level of the first one kept" == 12 — exact; rounding of the mean, elite rank: none | b | QDB (`rank`, `maxLevel`) |
| 016 | Geo.lua `DropRate` (54-85); AddItemTarget rate | TGD "drop rate weighted by the spawns" (exact 1090/101, Questie DropDB path); fallback tables, empty answer: none | b | Preset `Geo.dropDB` / `Geo.drops = {wowhead, pserver, fix}` |
| 017 | `Geo.IsEscort` (843-874) | none (TGD replaces it) | b | `QDB.Quest.GetRaw` or QGet (triggerEnd, objectivesText, specialFlags); reset `Geo.escort` |
| 018 | MakeStops loop (397-443) | TGD escort test: `stops[2] == item`, `stops[3] == escort` (exact source wait); nearest first, tie: none | b | none beyond MakeStops (no spots → `Nearest`) |
| 019 | Planner.lua `Geo.SkillNeed` (58-77); MakeStops skill step (447-454); Services.lua `NearestSkillTrainer` | TSK (exact levels 20/30, "QuestieDB asks for more", "the log asks for more"); step place and no-pin: none | b | SKILL; replace `Geo.NearestSkillTrainer` |
| 020 | Solver `S.WalkWay` (155-178), `WalkShape` (182-198), `S.WalkCost` (204-221) | TS #2 uses PATH_FACTOR = 1, so ×1.35, ×1.2 and 200 yd are untested (none) | a | none (P.k with the spec constants, `world.passes`, `zoneAt`) |
| 021 | Geo.lua `TravelSpeed`/`LearnMountSpeed` (383-396); `Pb.Player.speed` | TSD "new character: nothing inherited" (7), "mount speed learned apart" (9.8), "same character: found again" (11.2) — exact | b (done) / a (same speed on every leg) | `IsMounted`, `GetUnitSpeed` |
| 022 | WalkShape/WalkCost danger; `S.Paths` (334-366) | TS #2 "dangerous walk: no way round it through the hubs" 860 and "level high enough…" 300 — exact, but with DANGER_MARGIN 5 / FACTOR 3, so mechanism only | a (US2-2: 202.5); KD-001, OQ-001 | none |
| 023 | `S.Network` (273-328), `S.FlightDists`; `Geo.NodeUsable`, `Geo.Docks`, `Geo.Transports` | TS #11 (ship line, TRANSPORT_TIME = 60, `travel < 100`, weak); TGD "hunting spot: the fastest to reach, by transport" (weak); flight cost: none | a (US2-3: 130 s); b (faction filter) | b: OM transports, `UnitFactionGroup` |
| 024 | `Geo.AllSpawns`/`Geo.Spots`/`Geo.BestSpot` (Planner 268-365); `Pb.Spots`; `S.Variants` (858-870); `S.MoveSpots` | TGD "hunting spot: the fastest to reach, by transport" (exact spot); TS #7 "hunting spot variants keep the rules of their step" (rules only). Clusters, 400 cap, 30 yd: none | b (Spots); a (Variants) | QDB spawns, NET |
| 025 | `S.Route` (385-407), `NearHubs`, `S.Travel` | TS #2 (exact 860 via hubs / 300 direct); 480 s flat and 3 hubs: none | a | none |
| 026 | Roadbook.lua `CP.SkipStep` (937-958); `S.Network` ban, `S.Near`, Evaluate banNet (524, 568-571) | TS #11 "ban on the leg after the teleport", "teleports compared on that network", "not on the next legs: the line taken" (exact semantics, weak thresholds); flight ban, 200 yd, SkipStep → ban: none | a; b (SkipStep, `CP.Replan` stub) | b: TRF session |
| 027 | MakeStops `K.OVERHEAD/2`; `FlightPathStep`; MoveBinds BIND_WORK; GroupDungeons `DUNGEON_TIME*60`; ServiceStep SERVICE_TIME | none | b (MakeStops, GroupDungeons, ServiceStep); a (fm/bind work in the route) | — |
| 028 | Geo.lua `UnitTime`/`KillsPerItem`/`MobTime` (1156-1174); `Geo.SpotFactor` (343-348); MakeStops work; Pb.Spots | none | b (`Geo.SpotFactor`, `KillsPerItem`, `MobTime` are Geo fields; UnitTime through MakeStops) — US3-1 225, US3-2 281.25 | — |
| 029 | MakeStops escort (433-440, 458-463) | none (escort test checks order only) | b (KD-003, OQ-021) | `Geo.IsEscort` |
| 030 | MakeStops skill work (447-454), `K.SKILL_TIME` | none | b | `task.skillNeed` by hand |
| 031 | `S.MobXP` (21-40); `Geo.ObjectiveXP`; `S.StepXP` | TS #9 "monster XP below the maximum level" (> 0, weak), "none at the maximum level" (exact 0) | a (US4-1: 95/114/54) | — |
| 032 | `S.QuestXP` (43-53), `S.TurnInXP` (471-482); QuestData `DBXP` | TS #10 "no base XP: the game's figure" 2000, "no quest level and no figure now: the step's" 700, "maximum level: no XP" 0 — exact but fallback branches only | a | — |
| 033 | Planner.lua `Geo.XPNeeded`/`XPNeededTable` (232-245); `S.LevelUp` (447-454); Evaluate `need = xpMax` | none | a; b (XPNeeded) | b: LV |
| 034 | Evaluate (584-593), StepXP dungeon | none | a (OQ-004, OQ-006) | — |
| 035 | Custom.lua `Geo.CustomConstraints` (620-659) | TRF #5 "turn-in before an objective in an instance: nothing computed" (weak, via RouteRules); TNF "the solver's rules: the monsters before the talk, once" (partial) | b (pure on hand tasks; OQ-013) | — |
| 036 | `ObjectiveOrder`/`StepObjective` (597-616); `S.FreeObjective`/`S.RankPreds` (810-853) | TNF "an objective kept at its place: after the one before it" (exact == 1), "free objectives: no order between them" (== 0), "…once" — talk/kill/object only; buy, escort, afterSource: none | b / a (OQ-002, OQ-003) | — |
| 037 | MakeStops glue (438, 459-463); GroupDungeons glue drop (583); Pb.Custom glueTo; `S.Rules`/`ValidCustom`/`CheapestSlot` | TS "glued block after what it needs" (exact order), "no rule left out"; game side: none | a; b (MakeStops, GroupDungeons; OQ-021) | — |
| 038 | `CustomPlanSteps` pres (98-103); CustomConstraints prerequisites (653-657) | TRF #5 "follow-up before its prerequisite is turned in: nothing computed" (weak) | b (OQ-012) | — |
| 039 | `S.Rules` (1178-1217); `Geo.ListRoute` orderWarn (743-760) | TS #7 "every step placed", "a rule outside the cycle holds", "one step of the cycle marked" (exact); orderWarn: none | a + b (ListRoute) | — |
| 040 | CustomTask reqLevel; `Pb.Step` reqLevel; Evaluate (541-544); `S.Objective` LEVEL_PENALTY (677-694, 1172); ListRoute levelWarn | none | a (KD-002, OQ-008) | — |
| 041 | Roadbook.lua `CP.NearbyCheck` (550-596), `CP.StepLevelOk` (491-501); `Geo.MaxQuestLevel`; Custom.lua `ApplyNearFirst`/`StepsReachable`/`StepKey` (663-719); Events.lua ticker 3 s | TNF "nearby alone: not brought first", "with the one before it nearby: both first", "free objective nearby: brought first", the two "saved Roadbook: …" checks; TRF #3 "one place first", #5 (3 checks); TE "elite excluded by the setting", "elite included: elite gap" (exact MaxQuestLevel). City, 150 yd, busy/service gates, nearSeen: none | b | POS, `CP.Busy`, `Geo.ZoneIdAt` |
| 042 | Route.lua `Geo.RecallSources` (326-348); `S.AddRecalls` (712-759), `S.Simulate` (763-782), Evaluate hearth branch | TS #3 "one rune: one teleport", "no shared reagent: one charge each", "second use of the rune: a rule broken" (exact); "reagent of a way back in the problem". 120 s, glue, cooldown spacing, 4 passes: none | a (US2-4: gain 270); b (sources) | b: Settings, `Geo.HearthReady`/`SpellKnown`/`ItemCount` |
| 043 | `Geo.CurrentBind` (236-242), `Geo.GuessBind` (192-233), `Geo.TeleportDest` (310-320) | TSR "teleport destination cached then forgotten" (weak); bind: none | b | `GetBindLocation`, `LearnedChar().bind`, Innkeepers, ZonesNamed, WorldPos |
| 044 | `S.MoveBinds` (1691-1716); Services.lua `Geo.Innkeepers` | TS #5 "useless bind removed from the list" (removal only); insertion: none | a | — |
| 045 | Services.lua `Geo.FlightMasters` (232-254); `S.MoveFlightMasters` (1676-1688), `S.AddNearbyFlightMasters` (1808-1828), Evaluate fm (579-582) | TFM "map position of the node", "named after the node…" (exact fallback); tests/test_saved_step_fields.lua laterFM; solver side: none | a (OQ-007); b (150 yd) | — |
| 046 | `S.Objective` (677-694), `S.SearchTry` (1456-1465) | none direct | a (US6-2) | — |
| 047 | `S.Optimize` (1852-1874), `BuildCustom` (1240-1267), `CheapestSlot`/`ListRange`, `LocalSearch` (1731-1742), `DestroyAndRebuild` (1780-1803), `WithoutQuests` | TS #5, #6 "quest destroyed with its follow-up and the visit after it" (exact), "rebuilt in an order the rules allow", #7, glue. No `Optimize(P, "custom")` at all | a; c implicitly (OQ-014) | — |
| 048 | NewSearch seed (1428-1432), `S.SearchOut` (1439-1442), Route.lua `Geo.Solve` (407-411), `S.OPT` | none. BC diffs the working tree against main at `--evals 1500`: implicit, and across two revisions | a (Optimize twice on copies, `S.clock` nil) or c (OQ-007, OQ-015) | — |
| 049 | Route.lua `Geo.FromSolver` (416-457), `AddTransportStops` | none | b (or a for rawXP vs stepXP) | WORLD pieces; `Geo.RecallStep`, `Geo.FlightMasterStep` |
| 050 | Route.lua `Geo.KeepDone` (464-506); Roadbook.lua `Geo.Recompute` (248-251) | TRF #7 (failure keeps the history, DropUnlisted only), TSR "only the steps done kept" (KeepOnlyDone); total: none | b (`Geo.KeepDone` direct) | `Geo.Trace` stub |
