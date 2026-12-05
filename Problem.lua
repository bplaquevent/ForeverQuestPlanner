-- Forever Quest Planner: the Roadbook problem, read from the game for the solver (Solver.lua): world
-- (flight network, docks, passes, innkeepers, flight masters, ways back), character, and the Roadbook
-- list with its order rules.
-- Built for the planning in game (Geo.Problem, live: each step keeps its game step in `src`) and
-- captured by /fqp dump into ForeverQuestPlannerBench for the offline test bench (tools/bench.lua):
-- plain tables only, with the map of the zones around the points (the bench has no map API).

local _, ns = ...
local CharKey, Geo, K, L, OM = ns.CharKey, ns.Geo, ns.K, ns.L, ns.OM
local PlayerPos, Print, QDB, QGet, Settings = ns.PlayerPos, ns.Print, ns.QDB, ns.QGet, ns.Settings
local AllPrereqs, State, QuestPrereqs = ns.AllPrereqs, ns.State, ns.QuestPrereqs
local TravelSpeed, UnitTime, LogById = ns.TravelSpeed, ns.UnitTime, ns.LogById
local QuestBlockers, SaveCapture = ns.QuestBlockers, ns.SaveCapture
local RouteSolver = ns.RouteSolver

local Pb = {}
K.BENCH_MARGIN = 2       -- capture: map cells added around the points
K.SPOT_ALTS = 8          -- hunting spots offered to the solver for an objective (the densest ones)

-- Hunting spots of an objective step (monsters to kill or to loot): the densest ones, each with the
-- time it takes there (density: less walking between fights). The solver picks the one costing the
-- least with the route around it (detour + hunting). nil: one place only.
function Pb.Spots(st, live)
  local r = st.r
  if st.kind ~= "obj" or st.escort or not (r and r.tg and r.tg.mobIds) then return nil end
  local spots = Geo.Spots(r.tg)
  if not spots or #spots < 2 then return nil end
  local kills = r.tg.kind == "item" and r.count * Geo.KillsPerItem(r.tg) or r.count
  local out = {}
  for i = 1, math.min(#spots, K.SPOT_ALTS) do
    local sp = spots[i]
    out[i] = { p = Geo.CopyPoint(sp.p), n = sp.n, work = r.count * UnitTime(r.tg) * Geo.SpotFactor(sp, kills),
      spot = live and sp or nil }
  end
  return out
end

-- A route step or a quest step: what the solver needs to evaluate it. live: keeps the game step (src).
function Pb.Step(st, live)
  local t = st.task or {}
  local o
  if st.r and st.r.tg then
    local tg = st.r.tg
    local kills = (tg.kind == "item" and st.r.count * Geo.KillsPerItem(tg)) or (tg.kind == "kill" and st.r.count) or nil
    o = Geo.StepObjective(st)
    o.name, o.count, o.kills = tg.name, st.r.count, kills
    o.mobLevel, o.elite, o.rate = tg.mobLevel, tg.elite or nil, tg.rate
  end
  local members
  if st.kind == "dungeon" and t.members then
    members = {}
    for _, m in ipairs(t.members) do members[#members + 1] = Pb.Step(m) end
  end
  return { kind = st.kind, p = Geo.CopyPoint(st.p), work = st.work, xp = st.xp, id = t.id, title = t.title, obj = o,
    glue = st.glue or nil, escort = st.escort or nil, via = st.via, bindDest = st.bindDest,
    fmNode = st.fmNode or (st.fmHub and st.fmHub.node) or nil,
    spotN = st.spot and st.spot.n, at = st.at, search = st.search, mode = t.mode, members = members, inside = st.inside
      and true or nil,
    reqLevel = st.kind == "take" and not t.levelWarn and t.reqLevel or nil, src = live and st or nil,
    spots = Pb.Spots(st, live) }
end

-- Quest level and base XP (QuestieDB) of every quest met, for the XP at any player level.
function Pb.AddQuest(P, id, title)
  if not id or P.quests[id] then return end
  local row = QDB.xp and QDB.xp[id]
  local blockers = QuestBlockers(id)
  P.quests[id] = { title = title, qLevel = row and row[1], baseXP = row and row[2],
    reqLevel = QGet(QDB.Quest, id, "requiredLevel"), blockers = blockers[1] and blockers or nil }
end

-- Custom list as the game plans it: its quests, dungeon visits and order rules.
-- near: steps on the spot first (Geo.ApplyNearFirst).
-- Returns { tasks, steps, pred, dungeons, unplanned } (game objects), or nil and the reason.
function Geo.CustomPlanSteps(pos, plevel, near)
  local list = Geo.CustomList()
  local svc = Geo.ServiceStep()
  if #list == 0 and not svc then
    return nil, L["The list is empty: add quests with the \"Add\" button of the other tabs."]
  end
  local logById = LogById()
  local notInLog = {}
  for _, it in ipairs(list) do
    if not logById[it.id] then notInLog[#notInLog + 1] = it.id end
  end
  Geo.AwaitTags(notInLog) -- for the names of the instance visits
  local tasks, byId, unplanned = {}, {}, {}
  for _, it in ipairs(list) do
    local ok, task, why = Geo.GuardInSteps(Geo.CustomTask, it, pos, plevel, logById)
    if ok and task then
      tasks[#tasks + 1] = task
      byId[it.id] = task
    else
      unplanned[#unplanned + 1] = { id = it.id, title = it.title, reason = ok and why or tostring(task) }
    end
    Geo.Yield()
  end
  if #tasks == 0 and not svc then return nil, L["No quest of the list can be located."], unplanned end
  for _, task in ipairs(tasks) do
    task.pres = {}
    for _, p in ipairs(AllPrereqs(task.id)) do
      if byId[p] and byId[p] ~= task then task.pres[#task.pres + 1] = byId[p] end
    end
  end
  local dungeons = Geo.GroupDungeons(tasks)
  local pred = Geo.CustomConstraints(tasks)
  local steps, seen = {}, {}
  if svc then steps[1] = svc end -- service shortcut: before every other step
  for _, task in ipairs(tasks) do
    for _, s in ipairs(task.order) do
      if not seen[s] then
        seen[s] = true
        steps[#steps + 1] = s
      end
    end
  end
  if near then Geo.ApplyNearFirst(tasks, steps, pred, near, svc) end -- steps on the spot first
  if svc then
    for i = 2, #steps do
      pred[steps[i]] = pred[steps[i]] or {}
      table.insert(pred[steps[i]], svc)
    end
  end
  return { tasks = tasks, steps = steps, pred = pred, dungeons = dungeons, unplanned = unplanned, service = svc }
end

-- The custom list for the solver: steps (ci = index, ti = quest index, glueTo = the step it follows
-- right away), order rules by index.
function Pb.Custom(P, cp, live)
  local out = { tasks = {}, steps = {}, pred = {}, unplanned = cp.unplanned }
  local ci, ti = {}, {}
  for i, task in ipairs(cp.tasks) do
    ti[task] = i
    out.tasks[i] = { id = task.id, title = task.title, xp = task.xp }
    Pb.AddQuest(P, task.id, task.title)
  end
  for i, s in ipairs(cp.steps) do
    local st = Pb.Step(s, live)
    st.ci = i
    st.ti = s.kind ~= "dungeon" and ti[s.task] or nil
    out.steps[i] = st
    ci[s] = i
  end
  for _, task in ipairs(cp.tasks) do
    for k = 2, #task.order do
      local s = task.order[k]
      if s.glue and ci[s] then out.steps[ci[s]].glueTo = ci[task.order[k - 1]] end
    end
  end
  for s, list in pairs(cp.pred) do
    if ci[s] then
      local l = {}
      for _, p in ipairs(list) do
        if ci[p] then l[#l + 1] = ci[p] end
      end
      out.pred[ci[s]] = l
    end
  end
  out.first = cp.service and ci[cp.service] or nil -- service shortcut: always the first step
  P.custom = out
end

-- What the travel model needs: flight network, docks and their lines, passes, into w.
-- live: zones read from the map when needed; otherwise the passes are copied (plain tables).
function Pb.Network(w, live)
  local known = Geo.KnownNodes()
  local usable = {}
  w.nodes = {}
  for id in pairs(OM.FlightNodes()) do
    if Geo.NodeUsable(id) then
      usable[id] = true
      w.nodes[#w.nodes + 1] = { id = id, name = Geo.NodeName(id), p = Geo.NodePoint(id), known = known[id] or nil }
    end
  end
  table.sort(w.nodes, function(a, b) return a.id < b.id end)
  w.edges = {}
  for _, e in ipairs(OM.FlightPaths()) do
    if usable[e.from] and usable[e.to] then w.edges[#w.edges + 1] = { e.from, e.to, e.length } end
  end
  local dk = Geo.Docks()
  w.docks, w.links = {}, {}
  for _, d in ipairs(dk.docks) do w.docks[#w.docks + 1] = { name = d.name, p = Geo.CopyPoint(d.p) } end
  for _, l in ipairs(dk.links) do w.links[#w.links + 1] = { l[1], l[2], l[3] } end
  if live then
    w.passes = Geo.Passes()
  else
    w.passes = {}
    for _, ps in ipairs(Geo.Passes()) do w.passes[#w.passes + 1] = { c = ps.c, x = ps.x, y = ps.y, a = ps.a,
      b = ps.b } end
  end
  if live then
    -- Zone of a point (map API, cached by Geo.ZoneIdAt), its name and its levels (OpenMap), read when needed.
    w.zoneAt = function(p) return (Geo.ZoneIdAt(p)) end
    w.zones = setmetatable({}, { __index = function(t, id)
      local lv = OM.ZoneLevels()[id]
      local info = C_Map.GetMapInfo(id)
      local z = { min = lv and lv.min, max = lv and lv.max, name = info and info.name }
      t[id] = z
      return z
    end })
  end
end

-- The travel model's world (the Network above), innkeepers, flight masters, ways back, bind location.
function Pb.World(P, live)
  local w = {}
  Pb.Network(w, live)
  w.inns = {}
  for _, inn in ipairs(Geo.Innkeepers()) do w.inns[#w.inns + 1] = { id = inn.id, name = inn.name,
    p = Geo.CopyPoint(inn.p) } end
  w.fms = {}
  for _, fm in ipairs(Geo.FlightMasters()) do
    w.fms[#w.fms + 1] = { id = fm.id, node = fm.node, name = fm.name, p = Geo.CopyPoint(fm.p) }
  end
  w.recall = {}
  for _, s in ipairs(Geo.RecallSources()) do
    w.recall[#w.recall + 1] = { key = s.key, bind = s.bind or nil, p = Geo.CopyPoint(s.p), cast = s.cast, cd = s.cd,
      ready = s.ready, charges = s.charges, reagent = s.reagent, spell = s.spell, name = s.name }
  end
  local bind, bindName = Geo.CurrentBind()
  w.bind, w.bindName = Geo.CopyPoint(bind), bindName
  P.world = w
end

-- The solver's world outside a computation (directions, distances, services, a saved Roadbook's
-- transports), built again when a pass is learned (Geo.PassesChanged) and once the game gives the
-- town names of the docks.
function Geo.World()
  local W = Geo.liveWorld
  if W and (Geo.liveNamed or not Geo.taxiNames) then return W end
  local P = { k = K, world = {} }
  Pb.Network(P.world, true)
  Geo.liveWorld, Geo.liveNamed = ns.Solver.World(P), Geo.taxiNames ~= nil
  return Geo.liveWorld
end

-- Transport network of that world: with the flight paths known now (or `known`), at `speed`.
function Geo.Net(speed, known)
  return ns.Solver.Network(Geo.World(), known or Geo.KnownNodes(), speed)
end

-- Every point of a capture, by continent.
function Pb.Points(P)
  local out = {}
  local function add(p)
    if p and p.c and p.x then
      out[p.c] = out[p.c] or {}
      table.insert(out[p.c], p)
    end
  end
  local function addSteps(list)
    for _, s in ipairs(list or {}) do
      add(s.p)
      addSteps(s.members)
    end
  end
  local w = P.world
  for _, n in ipairs(w.nodes) do add(n.p) end
  for _, d in ipairs(w.docks) do add(d.p) end
  for _, ps in ipairs(w.passes) do add(ps) end
  for _, inn in ipairs(w.inns) do add(inn.p) end
  for _, fm in ipairs(w.fms) do add(fm.p) end
  for _, s in ipairs(w.recall) do add(s.p) end
  add(w.bind)
  add(P.player.pos)
  for _, t in ipairs(P.tasks or {}) do addSteps(t.stops) end
  addSteps(P.custom and P.custom.steps)
  for _, b in pairs(P.baseline or {}) do addSteps(b.route) end
  return out
end

-- Capture: zone of every map cell (K.ZONE_CELL yards) of the box holding the points, per continent:
-- rows of "zone*count" runs (zone uiMapID, 0 = none), with the zones' level ranges.
function Pb.Grid(P)
  local cell = K.ZONE_CELL
  local grid, zones, cells = {}, {}, 0
  for c, pts in pairs(Pb.Points(P)) do
    local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(pts) do
      x0, x1 = math.min(x0, p.x), math.max(x1, p.x)
      y0, y1 = math.min(y0, p.y), math.max(y1, p.y)
    end
    local ix0, ix1 = math.floor(x0 / cell) - K.BENCH_MARGIN, math.floor(x1 / cell) + K.BENCH_MARGIN
    local iy0, iy1 = math.floor(y0 / cell) - K.BENCH_MARGIN, math.floor(y1 / cell) + K.BENCH_MARGIN
    local rows = {}
    for iy = iy0, iy1 do
      local runs, cur, n = {}, nil, 0
      for ix = ix0, ix1 do
        -- Not cached (many cells).
        local id, name = Geo.ZoneIdRaw({ c = c, x = (ix + 0.5) * cell, y = (iy + 0.5) * cell })
        id = id or 0
        if id ~= 0 and not zones[id] then
          local lv = OM.ZoneLevels()[id]
          zones[id] = { name = name, min = lv and lv.min, max = lv and lv.max }
        end
        if id == cur then
          n = n + 1
        else
          if cur then runs[#runs + 1] = cur .. "*" .. n end
          cur, n = id, 1
        end
      end
      runs[#runs + 1] = cur .. "*" .. n
      rows[#rows + 1] = table.concat(runs, ",")
      cells = cells + (ix1 - ix0 + 1)
      Geo.Yield()
    end
    grid[c] = { cell = cell, ix0 = ix0, iy0 = iy0, rows = rows }
  end
  P.world.grid, P.world.zones = grid, zones
  return cells
end

function Pb.Player(P, pos)
  local plevel = UnitLevel("player")
  local maxLevel = Geo.MaxLevel()
  local st = Settings()
  P.player = { level = plevel, xp = UnitXP("player"), xpMax = UnitXPMax("player"),
    rested = GetXPExhaustion and GetXPExhaustion() or 0, maxLevel = maxLevel, xpNeeded = Geo.XPNeededTable(),
    speed = TravelSpeed(), pos = Geo.CopyPoint(pos), faction = UnitFactionGroup("player"),
    class = select(2, UnitClass("player")), race = select(2, UnitRace("player")),
    settings = { noHearth = st.noHearth, noRecallSpells = st.noRecallSpells, noFMDetour = st.noFMDetour,
      noElite = st.noElite } }
end

function Pb.Constants(P)
  local k = {}
  for _, name in ipairs({ "PATH_FACTOR", "PASS_PATH_FACTOR", "PASS_MIN", "DANGER_MARGIN", "DANGER_FACTOR",
    "FLIGHT_SPEED", "FLIGHT_OVERHEAD", "TRANSPORT_TIME", "K_HUBS", "CROSS_CONTINENT", "ZONE_CELL", "HEARTH_TIME",
    "HEARTH_CD", "HEARTH_MIN_GAIN", "BIND_WORK", "INN_DETOUR", "OVERHEAD", "MOB_TIME", "ELITE_MOB_TIME",
    "KILLS_NO_RATE", "DUNGEON_TIME", "SERVICE_TIME", "SKILL_TIME", "ESCORT_SPEED", "ESCORT_MARGIN", "ELITE_RANKS" }) do
    k[name] = K[name]
  end
  P.k = k
end

-- Roadbook problem from the game, for the solver (inside a computation spread over frames: Geo.Yield).
-- cp: the list (Geo.CustomPlanSteps); without it, the world and the character alone.
function Geo.Problem(pos, cp)
  local P = { quests = {} }
  Pb.Constants(P)
  Pb.Player(P, pos)
  P.player.posSrc = pos
  Pb.World(P, true)
  if cp then Pb.Custom(P, cp, true) end
  return P
end

---------------------------------------------------------------------------
-- Facts for the new solver (specs/004-solver-rewrite, data-model.md): read from the game, nothing
-- computed (spec 004 FR-002)
---------------------------------------------------------------------------
-- The order rules that Geo.ApplyNearFirst adds to the list's: { { a, b } } game steps, a before b.
function Pb.NearRules(cp, near)
  local before = {}
  for _, s in ipairs(cp.steps) do before[s] = #(cp.pred[s] or {}) end
  Geo.ApplyNearFirst(cp.tasks, cp.steps, cp.pred, near, cp.service)
  local out = {}
  for _, s in ipairs(cp.steps) do
    local list = cp.pred[s] or {}
    for k = (before[s] or 0) + 1, #list do out[#out + 1] = { list[k], s } end
  end
  return out
end

-- The fact indices of a game step (a dungeon visit: its members'), through their key (Geo.FactKey).
function Pb.FactIndices(st, byKey)
  if st.kind == "dungeon" then
    local out = {}
    for _, m in ipairs(st.task and st.task.members or {}) do
      for _, i in ipairs(Pb.FactIndices(m, byKey)) do out[#out + 1] = i end
    end
    return out
  end
  if st.kind == "service" then return { byKey.service } end
  local task = st.task or {}
  local index = st.search and st.search.i or (st.r and Geo.TargetIndex(task.targets, st.r.tg))
  return { byKey[Geo.FactKey(st.kind, task.id, index)] }
end

-- The quests of the facts: data of the database and of the log, prerequisites and exclusive quests kept
-- to the list.
function Pb.FactQuests(tasks)
  local inList, out, log = {}, {}, LogById()
  for _, task in ipairs(tasks) do inList[task.id] = true end
  local function kept(ids)
    local l = {}
    for _, q in ipairs(type(ids) == "table" and ids or {}) do
      if inList[q] then l[#l + 1] = q end
    end
    return l
  end
  for _, task in ipairs(tasks) do
    local id, row = task.id, QDB.xp and QDB.xp[task.id]
    local all, any = QuestPrereqs(id)
    local q = log[id]
    out[id] = { title = task.title, qLevel = row and row[1], baseXP = row and row[2], xpNow = q and q.xp,
      reqLevel = QGet(QDB.Quest, id, "requiredLevel"), inLog = task.kind ~= "take", complete = task.kind == "turnin",
      prereq = { all = kept(all), any = kept(any) }, exclusive = kept(QGet(QDB.Quest, id, "exclusiveTo")) }
  end
  return out
end

-- The facts of the list cp (Geo.CustomPlanSteps) with P's constants, character and world; near: the
-- rules of Pb.NearRules.
function Pb.Facts(P, cp, near)
  local player = {}
  for k, v in pairs(P.player) do player[k] = v end
  local settings = {}
  for k, v in pairs(P.k) do settings[k] = v end
  for k, v in pairs(player.settings or {}) do settings[k] = v end
  player.settings, player.xpNeeded, player.posSrc = nil, nil, nil
  local facts = { player = player, xpTable = Geo.XPNeededTable(), settings = settings, world = P.world,
    quests = Pb.FactQuests(cp.tasks), steps = {}, rules = {}, unplanned = {} }
  local byKey = {}
  local function add(st)
    facts.steps[#facts.steps + 1] = st
    byKey[st.key] = #facts.steps
  end
  if cp.service then
    local sv = cp.service
    add({ kind = "service", points = { Geo.CopyPoint(sv.p) }, service = sv.task.service, title = sv.task.title,
      key = "service" })
  end
  for _, task in ipairs(cp.tasks) do
    for _, st in ipairs(Geo.QuestFacts(task, P.player.pos)) do add(st) end
  end
  local function rule(a, b)
    for _, i in ipairs(Pb.FactIndices(a, byKey)) do
      for _, j in ipairs(Pb.FactIndices(b, byKey)) do
        if i ~= j then facts.rules[#facts.rules + 1] = { i, j } end
      end
    end
  end
  for _, r in ipairs(near or {}) do rule(r[1], r[2]) end
  if cp.service then
    for j = 2, #facts.steps do facts.rules[#facts.rules + 1] = { 1, j } end -- the service first
  end
  for i, u in ipairs(cp.unplanned or {}) do facts.unplanned[i] = { id = u.id, title = u.title, reason = u.reason } end
  return facts
end

-- The facts of the Roadbook list in game (live world). opts: near (steps on the spot first), ban (a skipped
-- transport). nil, error, unplanned when no quest of the list can be planned. The "Not here" marks covering
-- every place of a quest are erased here (Geo.StartPlaces), before the solver (spec 004 FR-025).
function Geo.Facts(pos, opts)
  opts = opts or {}
  local cp, err, unplanned = Geo.CustomPlanSteps(pos, UnitLevel("player"))
  if not cp then return nil, err, unplanned end
  local near = opts.near and Pb.NearRules(cp, opts.near)
  local P = { quests = {} }
  Pb.Constants(P)
  Pb.Player(P, pos)
  Pb.World(P, true)
  local facts = Pb.Facts(P, cp, near)
  facts.ban = opts.ban
  return facts
end

---------------------------------------------------------------------------
-- /fqp dump: capture for the test bench
---------------------------------------------------------------------------
K.MEASURE_TIME = 30 -- seconds of evaluations measured by a capture (specs/004-solver-rewrite research R11)

-- The speed of the new solver in game (SC-006): the evaluations of the list's order (Simulate.Evaluate) for
-- K.MEASURE_TIME seconds in the computation's frames, kept in P.measure = { evals, seconds }.
function Pb.Measure(P)
  if not (P.facts and #P.facts.steps > 0 and debugprofilestop) then return end
  local NP = RouteSolver.Plan.Prepare(P.facts)
  local route = { NP.start }
  for _, st in ipairs(NP.placed) do route[#route + 1] = st end
  local function clock() return debugprofilestop() / 1000 end
  local ctx = RouteSolver.Context.New({ clock = clock, pause = Geo.Yield, seed = 1, maxTime = K.MEASURE_TIME,
    maxEvals = math.huge })
  while not RouteSolver.Context.Out(ctx) do RouteSolver.Simulate.Evaluate(NP, route, ctx) end
  P.measure = { evals = ctx.evals, seconds = clock() - ctx.t0 }
end

-- Capture work, spread over several frames (Geo.Yield).
-- The facts (Pb.Facts) are captured beside the former problem, with the same world (spec 004 FR-028).
function Pb.Capture(P)
  local cp = Geo.CustomPlanSteps(P.player.pos, P.player.level)
  if cp then Pb.Custom(P, cp) end
  Pb.World(P)
  P.cells = Pb.Grid(P)
  if cp then P.facts = Pb.Facts(P, cp) end
  Pb.Measure(P)
end

function Pb.Run(P)
  Geo.RunSliced(coroutine.create(function() Pb.Capture(P) end), function()
    SaveCapture(P)
    Print(string.format(L["Test bench capture done: %d quests, %d map cells. Type /reload to write it to the file."],
      P.custom and #P.custom.tasks or 0, P.cells))
  end, function(err)
    Print(L["Capture error: "] .. tostring(err))
  end, function()
    Print(L["Capture interrupted by a Roadbook computation: try again."])
  end)
end

-- The planner's Roadbook of the same problem (comparison base), when the list has quests.
function Pb.Baselines(P, done)
  if #Geo.CustomList() == 0 then return done() end
  Geo.RequestPlan(function(route, err, info)
    local out = { err = err, goal = "custom" }
    if route then
      out.route = { { kind = "start", p = Geo.CopyPoint(route[1].p), work = 0 } }
      for k = 2, #route do out.route[k] = Pb.Step(route[k]) end
    end
    if info then
      out.info = { total = info.total, xp = info.xp, mobXP = info.mobXP, count = info.count, skipped = info.skipped,
        levels = info.levels, plevel = info.plevel, speed = info.speed, discovered = info.discovered }
    end
    P.baseline.custom = out
    done()
  end)
end

function Geo.BenchDump()
  if State.co then
    Print(L["A Roadbook computation is running: try again in a moment."])
    return
  end
  local pos = PlayerPos()
  if not pos then
    Print(L["Unknown position (in an instance or map unavailable)."])
    return
  end
  Print(L["Capturing the Roadbook problem for the test bench…"])
  local P = { char = CharKey(), date = date("%Y-%m-%d %H:%M:%S"), quests = {},
    baseline = {}, frozen = Geo.FrozenRec() }
  Pb.Constants(P)
  Pb.Player(P, pos)
  Pb.Baselines(P, function()
    for _, b in pairs(P.baseline) do
      for _, s in ipairs(b.route or {}) do Pb.AddQuest(P, s.id, s.title) end
    end
    Pb.Run(P)
  end)
end

-- Shared with the next files.
ns.Problem = Pb
