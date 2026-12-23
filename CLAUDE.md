# Forever Quest Planner

@.specify/memory/constitution.md

The constitution above holds every rule of the project; this file is the technical guide only.

World of Warcraft addon for the **Forever** server (client 1.60.1, Interface 16001: Classic-era API, Lua 5.1),
depending on QuestieDB (quest data, NPC/object spawns, chains) and OpenMap (map, flight network).
No way to run the game here: check with `tools/test.sh` (needs Docker running), which runs in the test image
(`tools/docker/`: Lua 5.1, busted, luacov, luacheck, git) `tools/check.sh` (compiles every file, luacheck with
`.luacheckrc`, which holds the one list of the game's globals, `ns.X` imported before its export, new solver
conventions, references of the constitution) and `tests/run.sh` (tests with the game faked by `tests/harness.lua`,
then the busted specs `tests/**/*_spec.lua`, among them the Roadbook computation's checks, one per
requirement of spec 003, in `tests/computation/`, and the new solver's coverage).
New solver: files `Solver/` as the `.toc` lists them, `ns.RouteSolver.<Module>.<Function>`, tests in `tests/solver/`;
`tools/check_solver.lua` checks its conventions (see its header).
Roadbook solver: test bench `lua5.1 tools/bench.lua <SavedVariables or tools/cases/*.lua>` on the facts captured by
`/fqp dump`; `tools/bench_compare.sh` checks that a change leaves the routes of the saved cases as they are.
Session trace (`/fqp trace on`): `lua5.1 tools/trace.lua <SavedVariables> --char <Name-Realm>` writes an anonymised
report, read with the project skill `fqp-trace` (`.claude/skills/fqp-trace/SKILL.md`).
`tools/install.sh` copies the addon into the game for a test, its version carrying the commit (`X.Y.Z+<commit>`);
the game's AddOns folder is `FQP_ADDONS` in `.env`, set for this machine in `.env.local`.

## Workflow with OpusPlan

The model setting `opusplan` runs Opus in plan mode and Sonnet otherwise. Every judgement happens in plan mode;
leaving plan mode (ExitPlanMode) is the maintainer's validation; execution only transcribes what was approved.

| spec-kit step | Mode | What happens |
|---|---|---|
| `/speckit-constitution`, `/speckit-specify`, `/speckit-clarify` | Plan | Read code and sources, ask questions, write the artifact's full text in the plan file |
| ExitPlanMode | - | The maintainer validates the specification (or the amendment) |
| Writing the artifact | Execution | Run the `/speckit-*` command with the approved text, unchanged |
| `/speckit-plan`, `/speckit-tasks` | Plan | Design (alternatives × principles table), then tasks precise enough to need no decision: file, function, expected test |
| ExitPlanMode | - | The maintainer validates the plan and the tasks |
| Writing, then `/speckit-analyze` | Execution, then plan | The commands write the files; the read-only analysis is done in plan mode, an inconsistency goes back to its step |
| `/speckit-implement` | Execution | The tasks of `tasks.md`, tests first, `tools/test.sh` green; a task needing a decision not written down stops and goes back to plan mode |
| Review, `/speckit-converge` | Plan | Compare the code with the specification, review, then commit once the maintainer agrees |

The artifact's text goes through the plan file because plan mode can only edit that file: the spec-kit scripts
(creating `specs/NNN-…`) cannot run there.

## Files (load order = `ForeverQuestPlanner.toc`)

| File | Content |
|---|---|
| `Locales/Locales.lua`, `Locales/frFR.lua` | `ns.L` table; French translations |
| `Data/Passes.lua` | walking passes between zones known without having walked them, completed by those learned (`Geo.Passes`): Warcraft Wiki rows `ns.PASSES`, QuestieDB patrol NPCs `ns.PASS_PATROLS` (listed by `tools/patrol_npcs.py`) |
| `Data/Supplements.lua` | what the data we read lacks or gets wrong, completed: faction of the transport lines OpenMap does not give one (`ns.TRANSPORT_SUPPLEMENT`, `ns.TRANSPORT_KIND_FACTION`, read through `Geo.Transports`), QuestieDB's quest categories (`ns.SORT_*`), profession headers, capitals (`ns.CITY_MAPS`), class teleport spells (`ns.RECALL_SPELLS`), start bind points (`ns.START_BINDS`), continent maps, recognised sub titles and mailbox names |
| `Data/GameData.lua` | fixed facts of the game (Classic rules): professions (`ns.PROFESSIONS`: name, text name, trainer words), `ns.XP_TABLE` |
| `Solver/` | Roadbook solver in pure Lua (no game API, also run by `tools/bench.lua`), `ns.RouteSolver`, the only travel and XP model, also used by the game: context (clock, pause, randomness) `RouteSolver.lua`, XP and levels `XP.lua`, zones and passes `World.lua`, walks and danger `Walk.lua`, flights and lines `Network.lua`, hunting spots `Spots.lua`, time on the spot `Objectives.lua`, order rules, left-out quests and dungeon visits `Order.lua`, teleports and binds `Recall.lua`, route evaluation `Simulate.lua`, search `Search.lua`, API `Plan.lua` (`Plan.Run` with the saved order as `facts.incumbent` and `Result.kept`, `Plan.Improve` and `Plan.Reposition` of the adaptive check, `Plan.Travel`, `Plan.Legs`, `Plan.QuestXP`, `Plan.LevelReach`) |
| `Core.lua` | what every file shares: `Print`, errors told in the chat (`Guard` / `ErrorTrace`), `Color`, text normalisation for searches (`Normalize`), formats (`FormatTime`, `FormatNumber`, `MoneyText`, `CoinText`), bit test, `IsCompleted` / `IsInLog`, constants table `K`, `State` |
| `Migrations.lua` | saved data structure steps and engine in pure Lua (no game API, also loaded by `tools/bench.lua`): sets `Migrations.sets` (settings, questLogs, capture), `Current`, `Run`, `Copy` |
| `SavedData.lua` | saved data: `Settings` = the character's, `LearnedData` / `LearnedChar`, migration at load (`PrepareSaved`, kept copy `ForeverQuestPlannerBackup`: `RestoreFormer` / `DropFormer`), roots stamped (`QuestLogsRoot`), captures (`SaveCapture`), erasing (`EraseData`) |
| `Trace.lua` | the session trace's store (specs/008-session-trace): `Trace.Add` / `Mark` (entries as tab-separated strings), `Trace.Action` (the player's actions in the addon), `Trace.Popup` (answers to the addon's popups), bound and window `FQP_TRACE_FULL`, rotation at login `Trace.Load`, `Trace.Stats` at logout; the Roadbook's entries come through `Geo.Trace` (`Route.lua`) |
| `QuestData.lua` | QuestieDB access (`QDB`, `QGet`, `AllIds`, `QuestAllowed`, `NpcFriendly`, `PlayerFaction`, `QuestPrereqs` / `AllPrereqs`, `QuestMeta`, `ChainInfo`), dependencies check (`InitDeps`), quest givers texts, professions of the character |
| `QuestLog.lua` | quest log capture (`Snapshot`, read only through `LogRecord` / `LogQuests` / `LogById` / `LogEntry`), the game's quest tag (`GameTag` / `TagKind`) |
| `QuestAnalysis.lua` | what a quest done in a group is, dungeon, raid or PvP (`QuestKind` / `LogKind` / `IdKind`, names `K.KIND_*` in `Core.lua`), every kind of a set of quests, in one order (`SetKinds`, title `KindTitle`), the category of a quest, the same in every tab (pure rule `QuestCategory`, its facts `LogCategory` for a quest of the log / `IdCategory` for the others, grouping `GroupByCategory`, order `CompareCategories`: class, seasonal, zones, dungeons, raids, PvP, professions), interest of the log quests' rewards, `Analyze()` (analysis of the last capture, its quests in `categories`, without capturing: the caller calls `Snapshot()` first; returns copies of the captured quests: derived fields are never saved) |
| `OpenMapLink.lua` | the only file that knows OpenMap: checks at login (`OM.Init`), its data with named fields (flight nodes and paths, transports, instances, zone levels, learned flights), its worldmap functions, public API and pin sets, all as `ns.OM`. Nothing else reads the global `OpenMap` / `OpenMapAPI` |
| `QuestTags.lua` | loading of the quest data the game needs to give the tag of a quest out of the log: batches asked once per session (`RequestQuestTags` / `QuestTagsSettled` / `TagProgress`), event `QuestDataLoaded` |
| `Available.lua` | available quests: `CheckAvailable`, quests that keep one from being offered `QuestBlockers`, frame-sliced scan `StartScan` / `scan` (results shown once their tags are loaded; to scan again: `MarkScanDirty`), scan started by a display `ScanIfNeeded` |
| `Geo.lua` | world coordinates, travel times, zone passes (`Geo.ZoneIdAt`, `Geo.Passes`, walks in the live world `Geo.WalkWay`, learning `Geo.PassTick`), flight nodes (those of the character's class known from the start: `Geo.KnownNodes`), transport lines and docks (named after their town `Geo.DockName`), directions `RouteText`, points (`Geo.CopyPoint`), travel speed (mount speed learned by `Geo.LearnMountSpeed`), quest targets (`QuestTargets`, quest giver places `Geo.StartPlaces` (the ones found empty left out: `Geo.DismissPlace` / `ForgetDismissedPlaces`), a quest giver's point `Geo.GiverPoint`) |
| `Planner.lua` | computations spread over frames (`Geo.RunSliced`, `Geo.Yield`; a protected call that may pause: `Geo.GuardInSteps`, never `pcall` or `ns.Guard`), Roadbook model: profession level to turn in (`Geo.SkillNeed`), Nearby items, facts of a quest for the solver (`Geo.QuestFacts`, step identity `Geo.MakeStepKey`), elite quests (`Geo.IsEliteQuest`), waiting for tags in a computation (`Geo.AwaitTags`), what a quest is (`Geo.QuestTypes`, `Geo.IsFollowUp`, `Geo.LogTag`, `Geo.ToAbandon`), maximum level (`Geo.MaxLevel`), categories of the Available tab (`Geo.AvailableGroups`) |
| `Rewards.lua` | quest rewards: data (`Geo.QuestRewards` / `Geo.RewardItem`, index by item `Geo.RewardIndex`); they play no part in the Roadbook |
| `Services.lua` | service NPCs: profession trainers (`Geo.SkillTrainers`), flight masters and innkeepers (`Geo.ScanServices`), nearest vendor / repair / trainer / bank / mailbox (`Geo.NearestService`) |
| `Route.lua` | Roadbook route: transport stops from the solver's legs (`Geo.TravelStep`, `Geo.LegSteps`, network of a leg of a saved route `Geo.NetFor`), hearthstone and class teleports (`Geo.RecallSources`, `RecallState`, `RecallStep`), planning with the solver (`Geo.Solve`, its Result -> game route `Geo.FromSolver` / `Geo.GameStep`, history kept `Geo.KeepDone`), `Geo.RequestPlan` |
| `Custom.lua` | the Roadbook list: quests (`Geo.CustomAdd` / `CustomRemove`, `Geo.CustomChanged`, a quest out of it until a question is answered `Geo.CustomWithdraw` / `CustomRestore` / `CustomForget`), dungeon visit titles (`Geo.VisitTitle`), planning with the solver (`Geo.PlanCustom`, the Result read `Geo.ListRoute`: left-out quests with their reason `Geo.LeftOutText`), the Roadbook tab's quests (`Geo.RoadbookQuests` / `Geo.RoadbookCategories`, category of one `Geo.ListCategory`) |
| `Problem.lua` | the facts the solver receives, read from the game: `Geo.Facts` (tasks of the list `Geo.CustomPlanSteps`; `opts.adapt` gives the saved order as incumbent); the solver's world outside a computation `Geo.World` / `Geo.Net`; `/fqp dump` (`Geo.BenchDump`) captures the facts into `ForeverQuestPlannerBench` for `tools/bench.lua` |
| `UI/Tracking.lua` | quest tracking and map pins, the game's quest log (`OpenQuestDetails`), the world map (`Geo.OpenWorldMap`, `Geo.CombatNotice`), a quest shown at its place (`Geo.ShowQuestPlace`), abandoning a quest, "add / remove" buttons of the Roadbook list (`Geo.CustomToggle` / `CustomButton`) |
| `UI/QuestDesc.lua` | quest descriptions (`Geo.QuestTitle`, `Geo.DescLine`, whom to turn in to `Geo.TurnInLine`, title of a category `Geo.CategoryTitle`, badges, state icons, follow-ups `Geo.ChainLines`, `K.DESC`), state filters |
| `UI/ListEngine.lua` | window state, list engine (`RenderList`, `ListRow`, panes, click on a quest's line `Geo.QuestRowClick`), scrolling, searches, frame style of every window (`Geo.CreateWindow`) |
| `UI/Export.lua` | the quest log as text, to export |
| `UI/Tabs.lua` | Quest log (`RenderTodo`), Available (`RenderAvailable`, rewards line), Nearby (`RenderNear`) tabs |
| `UI/QuestLogHook.lua` | "+ Roadbook" button in the game's quest log (`Geo.QuestLogButtonInit` at login, `Geo.QuestLogButtonSync`) |
| `Roadbook.lua` | following the Roadbook, a new or adapted plan saved and redrawn (`Geo.AdoptPlan`), only the steps done kept (`Geo.KeepOnlyDone`), quests out of the list dropped after a failed computation (`Geo.DropUnlisted`), `CP` table: checkpoints/focus, auto-advance on game events (`CP.OnGameEvent`, one handler per kind of step in `STEP_EVENTS`), teleport cooldown checks (`CP.RecallCheck`, `CP.ScheduleRecallCheck`), abandoned quests `CP.QuestRemoved` / `AbandonAnswer`, Roadbook adapted `CP.Replan` (removed quest, skipped transport, quest giver found `CP.GiverFound`), adaptive following (`CP.AdaptCheck` every `K.ADAPT_TICK` s and at arrivals `CP.AdaptSoon`: the saved order, `CP.AdaptKeys`, against a better one from the position, a gain of `K.ADAPT_GAIN` s computes again; `CP.AdaptReady` gates, none aboard a boat or a zeppelin `CP.Aboard`, `CP.AdaptStamp` / `CP.AdaptDue` one search per situation), a computation left pending run again (`CP.ComputePending`, `CP.Resume`), flight masters activated out of turn `CP.FlightPathsLearned`, step order `CP.StepReady`, questions one window at a time (`CP.Ask` / `CP.Asked`), guards `CP.Busy` / `CP.RefuseWhileComputing` |
| `RoadbookStore.lua` | the saved Roadbook (`Geo.Freeze`, `Geo.Frozen`, `Geo.MarkDone`, steps removed or inserted with their levels only through `Geo.RouteRemove` / `RouteInsert`, `Geo.SaveRoute` after its steps change, saved fields `STEP_FIELDS` / `TASK_FIELDS`) |
| `ObjectiveButton.lua` | the floating Objective button: step description `CP.StepSummary` (title and list of parts; on one line for the chat: `CP.StepLine`), click, compass, service shortcuts |
| `RoadbookMap.lua` | Roadbook on OpenMap's map: map ownership (`Geo.MapClaim` / `MapRelease`, `Geo.MapOwner`; OpenMap's functions are called, never replaced), centering (`Geo.CenterMap`), drawing (`Geo.MapSync` / `MapDraw`) |
| `RoadbookPanel.lua` | Roadbook steps panel, a window of its own (`Geo.MapPanelSync`, header `Geo.MapPanelHeader`, placement `Geo.MapPanelPlace`, shown `Geo.MapPanelOpen` / `MapPanelShow`), step details `Geo.StepDetailLines` (tooltips of the panel and the map pins), right-click actions |
| `UI/Window.lua` | Roadbook tab (`RenderXP`: quests of the list `Geo.RoadbookQuestItems`), filter bars, `SelectTab`, `Refresh` |
| `UI/Settings.lua` | `K.PARAMS` and the settings window |
| `UI/MainFrame.lua` | `CreateMainFrame`, Roadbook tab controls `CreateRoadbookPanel`, export to file, minimap button |
| `Debug.lua` | debugging commands `/fqp quest` (`QuestDiag`) and `/fqp npc` (`Geo.NpcInfo`), in English on purpose |
| `TraceEvents.lua` | the session trace's sources: positions while moving and at the events that move the player (`TraceEvents.Tick`, `Position`), the game events of `K.TRACE_EVENTS` reduced to their numbers, XP and NPC ids, objective progress; own event frame, started by `Events.lua` (`Start` / `Stop`) |
| `Events.lua` | event frame (`PLAYER_LOGIN` init, quest/taxi/zone events), `/fqp` commands |

Find code with `grep -n "function Name\|Name =" *.lua UI/*.lua` instead of reading whole files.

## Sharing names between files

The import and export rules are in the constitution (Code Rules); `tools/check_imports.lua` checks them.

- Example of a forward call: `Refresh` in `Available.lua` forwards at run time to the real one in `UI/Window.lua`.
- Saved data: `Settings()` returns the character's own table (`ForeverQuestPlannerSettings.chars[CharKey()]`,
  one record per thing: `custom`, `roadbook`, `pin`, `mapSaved`, `dismissedPlaces`, `trackingPaused`);
  what is learned in game is apart, to be kept longer, in `LearnedData()` (zone passes, teleport arrivals, for
  every character) and `LearnedChar()` (mount speed, bind point: the current character's, dropped
  when the game's identifier of the character differs). Each set of saved data carries its structure version;
  a change of structure adds a step to `Migrations.sets` (`Migrations.lua`) with its test in
  `tests/test_migrations.lua`.
- Mutable variables read by several files live in the `State` table (`State.mainFrame`, `State.currentTab`,
  `State.availFilter`, `State.nearRadius`, search queries, the running computation
  `State.computing` / `State.co` / `State.planCbs`…).
- Lua limits (200 locals, 60 upvalues per function): that is why constants are in `K` and many functions are
  fields of `Geo` / `CP` instead of locals: add new functions there.
- Translations: French in `Locales/frFR.lua`, keys roughly alphabetical.
- Quest descriptions (every tab and the Objective button; to move to their own specification): white title with
  badges, then indented lines (`K.DESC_LINE`) in a fixed order: what to do and where, figures (XP in blue
  `K.DESC.xp`), follow-ups, warnings, blockers, rewards; informations separated by `K.DESC_SEP` (" · ").
  Build them with the `Geo.*` helpers of `UI/QuestDesc.lua`.

## Issues

Work is tracked in GitHub Issues (labels: `bug`, `enhancement`, `solver`, `roadbook`, `map`, `ui`, `data`).
Read them with `gh issue list` / `gh issue view <n>` when the maintainer cites a number or a topic.
