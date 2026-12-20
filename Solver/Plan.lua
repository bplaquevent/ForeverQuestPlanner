-- Forever Quest Planner: the new solver's entry (specs/004-solver-rewrite, contracts/route-solver.md): the
-- problem prepared from the facts.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local World, Network, Spots, Order = RouteSolver.World, RouteSolver.Network, RouteSolver.Spots, RouteSolver.Order
local XP, Search, Simulate = RouteSolver.XP, RouteSolver.Search, RouteSolver.Simulate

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
-- (Spots.Candidates), the start's network. forced: quests left out because the search found no place for them.
function Plan.Prepare(facts, forced)
  local pl = facts.player
  local P = { facts = facts, world = facts.world, k = facts.settings, player = pl, speed = pl.speed,
    quests = facts.quests, xpTable = facts.xpTable, ban = facts.ban, start = { kind = "start", p = pl.pos },
    incumbent = facts.incumbent }
  P.W = World.Build(facts.world, P.k)
  local kept
  kept, P.leftOut = Order.LeftOut(facts, forced)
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

-- The Result of data-model.md from the search X: each step of the route with its place, end, travel, time on
-- the spot, wait, XP, level and boardings (Network.Legs); the totals; quests left out; warnings; stats.
function Plan.Result(P, X, ctx)
  local res, route = X.res, {}
  for i = 2, #X.route do
    local leg = res.leg[i]
    route[#route + 1] = { step = X.route[i], point = res.point[i], endAt = res.endAt[i], travel = res.travel[i],
      onSpot = res.onSpot[i], wait = res.wait[i], xp = res.xp[i], level = res.level[i],
      legs = leg and Network.Legs(P.W, leg.net, leg.level, leg.from, leg.to) or {} }
  end
  local elapsed = ctx.clock() - ctx.t0
  local stoppedBy = (ctx.evals >= ctx.maxEvals and "evaluations") or (elapsed >= ctx.maxTime and "time") or "done"
  return { route = route, total = res.total, xp = res.xpTotal, questXP = res.questXP, mobXP = res.mobXP,
    levelAtEnd = res.levelAtEnd, leftOut = P.leftOut, warnings = P.warnings, kept = X.kept,
    stats = { evaluations = ctx.evals, elapsed = elapsed, stoppedBy = stoppedBy } }
end

-- The problem P moved to the position pos (spec 005): the player's copy and the start, nothing else.
function Plan.Reposition(P, pos)
  local player = {}
  for k, v in pairs(P.player) do player[k] = v end
  player.pos = pos
  P.player, P.start = player, { kind = "start", p = pos }
  return P
end

-- The key of a flight path activated (ref: its node) or a bind (ref: the inn's point) in a saved order
-- (Search.ExtraKey, spec 005).
function Plan.ExtraKey(kind, ref)
  return Search.ExtraKey(kind, ref)
end

-- The time left of the saved order (keys of its steps, Search.Order) and of the best order found from it within
-- ctx's limits, from P's position (spec 005): { saved, best, evaluations } (math.huge: no feasible order),
-- or nil, "mismatch" when the keys are not the placed steps of P.
function Plan.Improve(P, keys, ctx)
  local core = Search.Order(P, keys)
  if not core then return nil, "mismatch" end
  local X = Search.New(P, ctx)
  X.core = core
  X.res, X.route = Simulate.Run(P, core, ctx)
  X.value = Simulate.Value(X.res)
  local saved = X.value
  Search.Local(X)
  return { saved = saved, best = X.value, evaluations = ctx.evals }
end

-- The Roadbook of the facts (contracts/route-solver.md): the search, prepared again without the quests whose
-- steps it could not place (left out with "order", FR-010), until every step has its place.
function Plan.Run(facts, ctx)
  local forced = {}
  local P = Plan.Prepare(facts, forced)
  local X = Search.Run(P, ctx)
  while X.stuck do
    for _, id in ipairs(X.stuck) do forced[id] = true end
    P = Plan.Prepare(facts, forced)
    X = Search.Run(P, ctx)
  end
  return Plan.Result(P, X, ctx)
end

-- The time of the way from a to b on the network at that level (W: World.Build), and its boardings
-- (Network.Legs; none: a walk). The game's only travel time (spec 004 FR-003).
function Plan.Travel(W, net, level, a, b)
  return Network.Travel(W, net, level, a, b), Network.Legs(W, net, level, a, b)
end

-- The boardings of the leg a -> b.
function Plan.Legs(W, net, level, a, b)
  return Network.Legs(W, net, level, a, b)
end

-- The transport network of the known flight points ({ [node] = true }) at that speed, without the skipped
-- transport ban.
function Plan.Network(W, known, speed, ban)
  return Network.Build(W, known, speed, ban)
end

-- A quest's XP at that level (quest: qLevel, baseXP).
function Plan.QuestXP(quest, level, maxLevel)
  return XP.Quest(quest.qLevel, quest.baseXP, level, maxLevel)
end

-- The highest level reached before each quest of the facts (XP.Reach).
function Plan.LevelReach(facts)
  return XP.Reach(facts)
end

RouteSolver.Plan = Plan
