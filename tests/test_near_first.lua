-- Steps on the spot first (spec 003 FR-041) on the solver's order rules, the only ones (spec 004 FR-015: a
-- quest's objectives free between its pick-up and its turn-in): the facts' (Geo.ApplyNearFirst) and the saved
-- Roadbook's (CP.RouteRules).
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

local here = { c = 0, x = 0, y = 0 }
local files = H.files()
local hooks = {}
for i, f in ipairs(files) do
  if f == "Roadbook.lua" then
    hooks[files[i - 1]] = function(ns)
      ns.PlayerPos = function() return here end
      ns.QuestPrereqs = function(id) return id == 2 and { 1 } or {}, {} end
    end
  end
end
local env, ns = H.session(nil, hooks)
local Geo, CP = ns.Geo, ns.CP
env.UnitLevel = function() return 30 end
Geo.ZoneIdAt = function() return nil end
CP.StepLine = function() return "" end
CP.StepDone = function() return false end
CP.Busy = function() return false end
Geo.Tracking = function() return true end
Geo.ServicePending = function() return nil end

local RS = ns.RouteSolver

-- Quest 1 to do: its objectives ({ kind, distance from the player }), then its turn-in, far away; with quest 2,
-- its follow-up, to pick up near the player and turn in far away. The game steps, in that order.
local function quest(...)
  local task = { id = 1, title = "Q", kind = "do" }
  local steps = {}
  for i, o in ipairs({ ... }) do
    local tg = { kind = o[1], name = "target" .. i, ref = "npc:" .. i }
    steps[i] = { kind = "obj", task = task, p = { c = 0, x = o[2], y = 0 }, work = 1, key = "obj:1:npc:" .. i,
      r = { count = 1, tg = tg } }
  end
  steps[#steps + 1] = { kind = "turnin", task = task, p = { c = 0, x = 5000, y = 0 }, work = 1, key = "turnin:1" }
  local follow = { id = 2, title = "F", kind = "take" }
  steps[#steps + 1] = { kind = "take", task = follow, p = { c = 0, x = 10, y = 0 }, work = 1, key = "take:2" }
  steps[#steps + 1] = { kind = "turnin", task = follow, p = { c = 0, x = 6000, y = 0 }, work = 1, key = "turnin:2" }
  return steps
end

-- The facts of those steps, prepared (Plan.Prepare).
local function prepared(steps)
  local fsteps = {}
  for i, s in ipairs(steps) do
    fsteps[i] = { kind = s.kind, quest = s.task.id, points = { s.p }, key = s.key,
      objective = s.r and { kind = s.r.tg.kind, count = 1 } or nil }
  end
  local q = { qLevel = 30, baseXP = 100, inLog = true, prereq = { all = {}, any = {} } }
  local f = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = { 1 }, any = {} } }
  return RS.Plan.Prepare(dofile("tests/solver/support.lua").facts({ quests = { [1] = q, [2] = f },
    steps = fsteps }))
end

-- The rules of the steps wanted first (Geo.ApplyNearFirst): { before = { key, ... } } by key after.
local function nearFirst(steps, ...)
  local keys = {}
  for _, s in ipairs({ ... }) do keys[s.key] = true end
  local out = {}
  for _, r in ipairs(Geo.ApplyNearFirst(prepared(steps), { keys = keys })) do out[r[2]] = (out[r[2]] or 0) + 1 end
  return out
end

-- an objective nearby: brought first, whatever its kind (talk, event, place...)
do
  local steps = quest({ "kill", 3000 }, { "talk", 20 })
  local first = nearFirst(steps, steps[2])
  check("an objective nearby: before every other step", first["obj:1:npc:1"] == 1 and first["turnin:1"] == 1
    and first["take:2"] == 1)
  check("a turn-in nearby, its objectives far: not brought first", next(nearFirst(steps, steps[3])) == nil)
  check("a follow-up nearby, its prerequisite not turned in first: not brought first",
    next(nearFirst(steps, steps[4])) == nil)
end

-- the saved Roadbook, read again as after a reload
local function replans(...)
  local steps = quest(...)
  local route, tasks = { { kind = "start", p = here } }, {}
  for _, s in ipairs(steps) do
    route[#route + 1] = Geo.DeserializeStep(Geo.SerializeStep(s), tasks)
  end
  Geo.Frozen = function() return { route = route } end
  local asked = 0
  CP.nearSeen = {}
  CP.Replan = function() asked = asked + 1 return true end
  CP.NearbyCheck()
  return asked
end
check("saved Roadbook: an objective nearby: computed", replans({ "kill", 3000 }, { "talk", 20 }) == 1)
check("saved Roadbook: only a follow-up nearby: nothing computed", replans({ "kill", 3000 }) == 0)

-- one source of order rules: on the same quests, CP.RouteRules gives the rules of Plan.Prepare
do
  local steps = quest({ "kill", 3000 }, { "talk", 20 })
  local route, todo = { { kind = "start", p = here } }, {}
  for i, s in ipairs(steps) do
    route[i + 1] = s
    todo[i] = i + 1
  end
  local pred = CP.RouteRules(route, todo)
  local P = prepared(steps)
  local index, same = {}, true
  for i, s in ipairs(steps) do index[s] = i end
  for b, list in pairs(pred) do
    local want = {}
    for _, c in ipairs(P.rules.pred[index[b]] or {}) do want[c] = true end
    for _, a in ipairs(list) do same = same and want[index[a]] == true end
    same = same and #list == #(P.rules.pred[index[b]] or {})
  end
  for ci in pairs(P.rules.pred) do same = same and pred[steps[ci]] ~= nil end
  check("one source of order rules: the saved Roadbook's are the facts'", same)
end

finish()
