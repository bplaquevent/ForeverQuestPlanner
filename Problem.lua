-- Forever Quest Planner: the Roadbook problem read from the game for the solver (Solver/, ns.RouteSolver): the
-- facts (specs/004-solver-rewrite data-model.md) of the world (flight network, docks, passes, innkeepers, flight
-- masters, ways back), the character and the Roadbook list. Built for the planning in game (Geo.Facts) and
-- captured by /fqp dump into ForeverQuestPlannerBench for the offline test bench (tools/bench.lua): plain
-- tables only, with the map of the zones around the points (the bench has no map API).

local _, ns = ...
local CharKey, Geo, K, L, OM = ns.CharKey, ns.Geo, ns.K, ns.L, ns.OM
local PlayerPos, Print, QDB, QGet, Settings = ns.PlayerPos, ns.Print, ns.QDB, ns.QGet, ns.Settings
local State, QuestPrereqs = ns.State, ns.QuestPrereqs
local TravelSpeed, LogById = ns.TravelSpeed, ns.LogById
local SaveCapture = ns.SaveCapture
local RouteSolver = ns.RouteSolver

local Pb = {}
K.BENCH_MARGIN = 2       -- capture: map cells added around the points

-- The Roadbook list as the game plans it: its quests (Geo.CustomTask), the ones that cannot be planned with
-- their reason, the pending service. Returns { tasks, unplanned, service }, or nil and the reason.
function Geo.CustomPlanSteps(plevel)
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
  local tasks, unplanned = {}, {}
  for _, it in ipairs(list) do
    local ok, task, why = Geo.GuardInSteps(Geo.CustomTask, it, plevel, logById)
    if ok and task then
      tasks[#tasks + 1] = task
    else
      unplanned[#unplanned + 1] = { id = it.id, title = it.title, reason = ok and why or tostring(task) }
    end
    Geo.Yield()
  end
  if #tasks == 0 and not svc then return nil, L["No quest of the list can be located."], unplanned end
  return { tasks = tasks, unplanned = unplanned, service = svc }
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
  local world = {}
  Pb.Network(world, true)
  Geo.liveWorld, Geo.liveNamed = RouteSolver.World.Build(world, K), Geo.taxiNames ~= nil
  return Geo.liveWorld
end

-- Transport network of that world: with the flight paths known now (or `known`), at `speed`.
function Geo.Net(speed, known)
  return RouteSolver.Plan.Network(Geo.World(), known or Geo.KnownNodes(), speed)
end

-- Every point of a capture (its facts), by continent.
function Pb.Points(facts)
  local out = {}
  local function add(p)
    if p and p.c and p.x then
      out[p.c] = out[p.c] or {}
      table.insert(out[p.c], p)
    end
  end
  local w = facts.world
  for _, n in ipairs(w.nodes) do add(n.p) end
  for _, d in ipairs(w.docks) do add(d.p) end
  for _, ps in ipairs(w.passes) do add(ps) end
  for _, inn in ipairs(w.inns) do add(inn.p) end
  for _, fm in ipairs(w.fms) do add(fm.p) end
  for _, s in ipairs(w.recall) do add(s.p) end
  add(w.bind)
  add(facts.player.pos)
  for _, st in ipairs(facts.steps) do
    for _, p in ipairs(st.points or {}) do add(p) end
  end
  return out
end

-- Capture: zone of every map cell (K.ZONE_CELL yards) of the box holding the points, per continent:
-- rows of "zone*count" runs (zone uiMapID, 0 = none), with the zones' level ranges.
function Pb.Grid(facts)
  local cell = K.ZONE_CELL
  local grid, zones, cells = {}, {}, 0
  for c, pts in pairs(Pb.Points(facts)) do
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
  facts.world.grid, facts.world.zones = grid, zones
  return cells
end

function Pb.Player(P, pos)
  local plevel = UnitLevel("player")
  local maxLevel = Geo.MaxLevel()
  local st = Settings()
  P.player = { level = plevel, xp = UnitXP("player"), xpMax = UnitXPMax("player"),
    rested = GetXPExhaustion and GetXPExhaustion() or 0, maxLevel = maxLevel,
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

---------------------------------------------------------------------------
-- Facts for the new solver (specs/004-solver-rewrite, data-model.md): read from the game, nothing
-- computed (spec 004 FR-002)
---------------------------------------------------------------------------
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

-- The facts of the list cp (Geo.CustomPlanSteps) with P's constants, character and world; the service first.
function Pb.Facts(P, cp)
  local player = {}
  for k, v in pairs(P.player) do player[k] = v end
  local settings = {}
  for k, v in pairs(P.k) do settings[k] = v end
  for k, v in pairs(player.settings or {}) do settings[k] = v end
  player.settings = nil
  local facts = { player = player, xpTable = Geo.XPNeededTable(), settings = settings, world = P.world,
    quests = Pb.FactQuests(cp.tasks), steps = {}, rules = {}, unplanned = {} }
  local function add(st) facts.steps[#facts.steps + 1] = st end
  if cp.service then
    local sv = cp.service
    add({ kind = "service", points = { Geo.CopyPoint(sv.p) }, service = sv.task.service, title = sv.task.title,
      key = "service" })
  end
  for _, task in ipairs(cp.tasks) do
    for _, st in ipairs(Geo.QuestFacts(task, P.player.pos)) do add(st) end
  end
  if cp.service then
    for j = 2, #facts.steps do facts.rules[#facts.rules + 1] = { 1, j } end -- the service first
  end
  for i, u in ipairs(cp.unplanned or {}) do facts.unplanned[i] = { id = u.id, title = u.title, reason = u.reason } end
  return facts
end

-- The facts of the Roadbook list in game (live world). opts: near (steps on the spot first, Geo.ApplyNearFirst
-- on the solver's order rules), ban (a skipped transport). Returns the facts, nil, nil and the list (Geo.
-- CustomPlanSteps); nil, error, unplanned when no quest of the list can be planned. The "Not here" marks
-- covering every place of a quest are erased here (Geo.StartPlaces), before the solver (spec 004 FR-025).
function Geo.Facts(pos, opts)
  opts = opts or {}
  local cp, err, unplanned = Geo.CustomPlanSteps(UnitLevel("player"))
  if not cp then return nil, err, unplanned end
  local P = {}
  Pb.Constants(P)
  Pb.Player(P, pos)
  Pb.World(P, true)
  local facts = Pb.Facts(P, cp)
  facts.ban = opts.ban
  if opts.adapt then facts.incumbent = ns.CP.AdaptKeys() end -- the saved order, kept unless beaten (spec 005)
  if opts.near then
    local byKey = {}
    for i, st in ipairs(facts.steps) do byKey[st.key] = i end
    for _, r in ipairs(Geo.ApplyNearFirst(RouteSolver.Plan.Prepare(facts), opts.near)) do
      facts.rules[#facts.rules + 1] = { byKey[r[1]], byKey[r[2]] }
    end
  end
  return facts, nil, nil, cp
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

-- Capture work, spread over several frames (Geo.Yield): the facts of the list (the world copied, without the
-- map API), the map of the zones around their points, the speed of the solver in game.
function Pb.Capture(P, pos)
  local cp = Geo.CustomPlanSteps(UnitLevel("player"))
  if not cp then return end
  local F = {}
  Pb.Constants(F)
  Pb.Player(F, pos)
  Pb.World(F)
  P.facts = Pb.Facts(F, cp)
  P.cells = Pb.Grid(P.facts)
  Pb.Measure(P)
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
  local P = { char = CharKey(), date = date("%Y-%m-%d %H:%M:%S") }
  Geo.RunSliced(coroutine.create(function() Pb.Capture(P, pos) end), function()
    SaveCapture(P)
    Print(string.format(L["Test bench capture done: %d quests, %d map cells. Type /reload to write it to the file."],
      P.facts and #P.facts.steps > 0 and Geo.CountQuests(P.facts) or 0, P.cells or 0))
  end, function(err)
    Print(L["Capture error: "] .. tostring(err))
  end, function()
    Print(L["Capture interrupted by a Roadbook computation: try again."])
  end)
end

-- The number of quests of the facts.
function Geo.CountQuests(facts)
  local n = 0
  for _ in pairs(facts.quests) do n = n + 1 end
  return n
end

-- Shared with the next files.
ns.Problem = Pb
