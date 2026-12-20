-- Shared by the specs of spec 005 (adaptive following): a followed Roadbook of two distant groups, the
-- solver's Plan.Improve and the game's Geo.Facts / CP.Replan replaced by recorders. Loaded with dofile.
local M = dofile("tests/computation/support.lua")
local S = dofile("tests/solver/support.lua")
local A = { M = M, S = S }

local function quest() return { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } } end

-- The facts of the quests 1 (take, turnin) at x 0-300 and 2 at x 6000-6500, keys as the game steps' ones.
function A.facts()
  local function s(kind, id, x) return { kind = kind, quest = id, points = { S.pt(x) }, key = kind .. ":" .. id } end
  return S.facts({ quests = { [1] = quest(), [2] = quest() }, steps = { s("take", 1, 0), s("turnin", 1, 300),
    s("take", 2, 6000), s("turnin", 2, 6500) } })
end

-- A session following a Roadbook B then A (quest 2 first), the player at x. improve: what Plan.Improve gives.
function A.session(x, improve)
  local t = M.follow()
  local Geo, CP = t.Geo, t.CP
  t.pos.x = x or 0
  t.env.debugprofilestop = function() return 0 end
  t.env.GetTime = function() return 0 end -- the clock stands still: never aboard (spec 005 FR-001)
  t.factsCalls, t.improves, t.replans = 0, {}, {}
  Geo.Facts = function() t.factsCalls = t.factsCalls + 1 return A.facts() end
  Geo.CustomList = function() return { { id = 1 }, { id = 2 } } end
  Geo.Tracking, Geo.ServicePending = function() return true end, function() return nil end
  CP.StepDone = function(st) return st.done == true end
  CP.Busy = function() return false end
  CP.Replan = function(msg, opts) t.replans[#t.replans + 1] = { msg = msg, opts = opts } return true end
  t.result = improve or { saved = 0, best = 0, evaluations = 1 }
  t.ns.RouteSolver.Plan.Improve = function(P, keys, ctx)
    t.improves[#t.improves + 1] = { P = P, keys = keys, ctx = ctx }
    return t.result
  end
  t.route = M.freeze(Geo, M.gameStep("take", 2, 6000), M.gameStep("turnin", 2, 6500), M.gameStep("take", 1, 0),
    M.gameStep("turnin", 1, 300))
  return t
end

return A
