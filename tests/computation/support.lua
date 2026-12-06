-- Shared by the checks of the Roadbook computation (specs/003-roadbook-computation): the solver, problems
-- made by hand with the addon's own constants, and sessions of the addon with the game faked.
-- Loaded with dofile by the specs of tests/computation/ (its name does not end in _spec: busted skips it).
local H = dofile("tests/harness.lua")
local M = { H = H }

-- The constants the game gives the solver (Problem.lua), read once from a session of the addon.
local constants
function M.constants()
  if not constants then
    local _, ns = H.session(nil)
    local P = {}
    ns.Problem.Constants(P)
    constants = P.k
  end
  return constants
end

-- A fresh solver, loaded alone (no game): ns.RouteSolver (tests/solver/support.lua).
function M.solver()
  return dofile("tests/solver/support.lua").solver()
end

function M.pt(x, y, c) return { c = c or 0, x = x, y = y or 0 } end

-- A step of the facts: kind, quest, its place at x; extra merged.
function M.step(kind, quest, x, extra)
  local s = { kind = kind, quest = quest, points = { M.pt(x) } }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

-- A quest of the facts: level 30, 100 XP, to pick up, no prerequisite; extra merged.
function M.quest(extra)
  local q = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do q[k] = v end
  return q
end

-- Facts of data-model.md (tests/solver/support.lua M.facts): a level 30 character at x = 0 walking 7 yards a
-- second; extra merged.
function M.facts(extra)
  local facts = dofile("tests/solver/support.lua").facts(extra)
  facts.player.pos = M.pt(0)
  if extra and extra.player and extra.player.pos then facts.player.pos = extra.player.pos end
  return facts
end

-- The facts prepared for the search (Plan.Prepare).
function M.problem(RS, extra)
  return RS.Plan.Prepare(M.facts(extra))
end

-- A context (seed 12345) with a clock standing still; extra replaces its options.
function M.ctx(RS, extra)
  return dofile("tests/solver/support.lua").ctx(RS, extra)
end

-- The route of the placed steps of P in this order of their indices.
function M.route(P, ...)
  local r = { P.start }
  for _, ci in ipairs({ ... }) do r[#r + 1] = P.placed[ci] end
  return r
end

-- A search (Search.New) whose best route is core.
function M.search(RS, P, core, extra)
  local X = RS.Search.New(P, M.ctx(RS, extra))
  X.core = core
  X.res, X.route = RS.Simulate.Run(P, core, X.ctx)
  X.value = RS.Simulate.Value(X.res)
  return X
end

function M.count(route, kind)
  local n = 0
  for _, s in ipairs(route) do
    if s.kind == kind then n = n + 1 end
  end
  return n
end

-- The kinds of a route's steps (a Result's route or a route of the search, its start left out).
function M.kinds(route)
  local out = {}
  for i, e in ipairs(route) do
    local st = e.step or e
    if not (i == 1 and st.kind == "start") then out[#out + 1] = st.kind end
  end
  return table.concat(out, " ")
end

-- hooks[file loaded just before `file`] = fn: what fn replaces in ns is what `file` imports.
function M.before(file, fn, hooks)
  hooks = hooks or {}
  local files = H.files()
  for i, f in ipairs(files) do
    if f == file then hooks[files[i - 1]] = fn end
  end
  return hooks
end

function M.session(after) return H.session(nil, after) end

-- A session reading made-up QuestieDB rows: fake.quest / npc / item / object[id] = row, bags[item] =
-- count, friendly[npc] = false for a hostile one (nil: unknown). QuestieDB coordinate × 10 = yards.
function M.gameData(more)
  local fake = { quest = {}, npc = {}, item = {}, object = {}, bags = {}, friendly = {} }
  local hooks = {
    ["QuestData.lua"] = function(ns)
      ns.QGet = function(e, id, k) local row = fake[e] and fake[e][id] return row and row[k] end
      ns.QDB.Quest, ns.QDB.Npc, ns.QDB.Item, ns.QDB.Object = "quest", "npc", "item", "object"
      ns.QDB.dungeonOf = { [500] = 500 }
      ns.QDB.dungeons = { [500] = { "Gouffre", nil, nil, { { 12, 50, 50 } } } }
      ns.AreaName = function(a) return "area" .. a end
      ns.PlayerSkills = function() return {}, {}, true end
    end,
    ["QuestAnalysis.lua"] = function(ns)
      ns.IsCompleted = function() return false end
      ns.IsInLog = function() return false end
      ns.QuestAllowed = function() return true end
      ns.QuestPrereqs = function() return {}, {} end
      ns.QuestMeta = function() return nil end
      ns.GiverText = function() return "giver", "zone" end
      ns.DBXP = function() return 100 end
      ns.IdKind = function() return nil end
      ns.PlayerFaction = function() return "A" end
      ns.NpcFriendly = function(id) return fake.friendly[id] end
    end,
  }
  for k, fn in pairs(more or {}) do
    local first = hooks[k]
    hooks[k] = first and function(ns, env) first(ns, env) fn(ns, env) end or fn
  end
  local env, ns, log = H.session(nil, hooks)
  local Geo = ns.Geo
  env.UnitQuestTrivialLevelRange = function() return 8 end
  ns.QDB.lib, ns.QDB.raceMasks = { Enum = {} }, {}
  Geo.areaToUi, Geo.parent = { [12] = 12 }, {}
  env.CreateVector2D = function(x, y) return { GetXY = function() return x, y end } end
  env.C_Map = {
    GetWorldPosFromMapPos = function(_, v)
      local x, y = v:GetXY()
      return 0, env.CreateVector2D(x * 1000, y * 1000)
    end,
    GetMapPosFromWorldPos = function() return nil end,
  }
  ns.OM.Instances = function() return {} end
  Geo.ItemCount = function(id) return fake.bags[id] or 0 end
  Geo.dropDB, Geo.drops = false, false
  return env, ns, log, fake
end

-- The game's solver world (Geo.World / Geo.Net) made from a hand-made world.
function M.useWorld(ns, world, speed)
  local RS = ns.RouteSolver
  local W = RS.World.Build(world or {}, M.constants())
  local known = RS.Network.KnownStart({ world = world or {} })
  ns.Geo.World = function() return W end
  ns.Geo.Net = function(sp, kn) return RS.Plan.Network(W, kn or known, sp or speed or 7) end
  return W
end

-- A session following the Roadbook, its timers run by tick(), with the quest rows (data), the
-- prerequisites and the position given by the test.
function M.follow()
  local data, pos = {}, M.pt(0)
  local posKnown, geoReady = true, true
  local hooks = M.before("Geo.lua", function(ns)
    ns.QGet = function(_, id, key) return data[id] and data[id][key] end
    ns.IsInLog, ns.IsCompleted = function() return false end, function() return false end
  end)
  M.before("Roadbook.lua", function(ns)
    ns.PlayerPos = function() if posKnown then return pos end end
    ns.GeoReady = function() return geoReady end
    ns.Snapshot = function() end
  end, hooks)
  M.before("Custom.lua", function(ns)
    ns.QuestPrereqs = function(id) local d = data[id] or {} return d.group or {}, d.single or {} end
  end, hooks)
  local env, ns, log = H.session(nil, hooks)
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  local timers = {}
  env.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
  env.StaticPopup_Show = function(which, text, _, d)
    log.popups[#log.popups + 1] = { which = which, text = text, data = d }
    return {}
  end
  env.date = function() return "12:00" end
  env.UnitLevel = function() return 30 end
  local Geo, CP = ns.Geo, ns.CP
  Geo.RecallState = function() return {} end
  Geo.Trace = function() end
  Geo.MapSync = function() end
  Geo.SyncQuestLogButton = function() end
  Geo.ZoneIdAt = function() return nil end
  CP.StepLine = function() return "" end
  CP.RefreshButton = function() end
  return { env = env, ns = ns, Geo = Geo, CP = CP, State = ns.State, log = log, data = data,
    pos = pos,
    setPosKnown = function(v) posKnown = v end,
    setGeoReady = function(v) geoReady = v end,
    tick = function()
      local due = timers
      timers = {}
      for _, fn in ipairs(due) do fn() end
    end }
end

-- A game step of a quest, its key kind:id.
function M.gameStep(kind, id, x, extra)
  local s = { kind = kind, p = M.pt(x), task = { id = id, title = "q" .. tostring(id) }, work = 1,
    key = kind .. ":" .. tostring(id) }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

-- The saved Roadbook made of these steps, after a start at x = 0.
function M.freeze(Geo, ...)
  local route, levels = { { kind = "start", p = M.pt(0) } }, { 30 }
  for _, s in ipairs({ ... }) do
    route[#route + 1] = s
    levels[#levels + 1] = 30
  end
  Geo.Freeze(route, { count = 1, xp = 0, total = 0, levels = levels, custom = true })
  return route
end

-- Number of chat lines holding text.
function M.chat(log, text)
  local n = 0
  for _, line in ipairs(log.chat) do
    if tostring(line):find(text, 1, true) then n = n + 1 end
  end
  return n
end

return M
