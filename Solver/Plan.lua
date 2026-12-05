-- Forever Quest Planner: the new solver's entry (specs/004-solver-rewrite, contracts/route-solver.md): the
-- problem prepared from the facts.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local World, Network, Spots, Order = RouteSolver.World, RouteSolver.Network, RouteSolver.Spots, RouteSolver.Order

local Plan = {}

-- The places of a step and its dungeon: with a point outside any dungeon, the points outside (the step is
-- done outside, as spec 003 chose its nearest point); else the points of the first point's dungeon, inside.
function Plan.Inside(points)
  local outside, inside, instance = {}, {}, nil
  for _, p in ipairs(points or {}) do
    if not p.instance then
      outside[#outside + 1] = p
    elseif p.instance == (instance or p.instance) then
      instance, inside[#inside + 1] = p.instance, p
    end
  end
  if #outside > 0 or not instance then return outside, nil end
  return inside, instance
end

-- The problem prepared from the facts (data-model.md): world built, quests kept and left out (Order.LeftOut),
-- the kept steps (copies, with their dungeon: Plan.Inside) placed with their dungeon visits (Order.Visits),
-- the order rules (Order.Rules) with the facts' rules between kept steps, the places of each placed step
-- (Spots.Candidates), the start's network.
function Plan.Prepare(facts)
  local pl = facts.player
  local P = { facts = facts, world = facts.world, k = facts.settings, player = pl, speed = pl.speed,
    quests = facts.quests, xpTable = facts.xpTable, ban = facts.ban, start = { kind = "start", p = pl.pos } }
  P.W = World.Build(facts.world, P.k)
  local kept
  kept, P.leftOut = Order.LeftOut(facts)
  local keep, index = {}, {}
  for _, id in ipairs(kept) do keep[id] = true end
  P.steps = {}
  for i, st in ipairs(facts.steps) do
    if not st.quest or keep[st.quest] then
      local copy = {}
      for k, v in pairs(st) do copy[k] = v end
      copy.points, copy.instance = Plan.Inside(st.points)
      P.steps[#P.steps + 1] = copy
      index[i] = #P.steps
    end
  end
  P.factRules = {}
  for _, r in ipairs(facts.rules or {}) do
    if index[r[1]] and index[r[2]] then P.factRules[#P.factRules + 1] = { index[r[1]], index[r[2]] } end
  end
  P.placed = Order.Visits(P.steps, P.quests)
  P.warnings = Order.Rules(P).warnings
  for _, st in ipairs(P.placed) do Spots.Candidates(st) end
  P.known = Network.KnownStart(facts)
  P.net0 = Network.Build(P.W, P.known, P.speed)
  return P
end

RouteSolver.Plan = Plan
