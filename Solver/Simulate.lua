-- Forever Quest Planner: a route's times, XP, levels and feasibility for the new solver
-- (specs/004-solver-rewrite: US1, FR-004, FR-005, FR-006). P is the prepared problem (Plan.Prepare).

local _, ns = ...
local RouteSolver = ns.RouteSolver
local Context, XP, Network = RouteSolver.Context, RouteSolver.XP, RouteSolver.Network
local Objectives, Order, Recall = RouteSolver.Objectives, RouteSolver.Order, RouteSolver.Recall

local Simulate = {}

-- The teleports' state at the start: { [key] = { src, ready } }, and the charges left per pool.
function Simulate.Sources(P)
  local sources, charges = {}, {}
  for _, src in ipairs((P.world or {}).recall or {}) do
    sources[tostring(src.key)] = { src = src, ready = src.ready or 0 }
    if src.charges then charges[Recall.Pool(src)] = src.charges end
  end
  return sources, charges
end

-- A teleport of the route at time t (E: the evaluation going on): its wait, its cast as travel, its arrival;
-- one not ready, unknown or without charges left breaks the route (E.res.recalls: its index).
function Simulate.Teleport(E, i, st)
  local s = E.sources[tostring(st.via)]
  if not s then
    E.res.recalls[#E.res.recalls + 1] = i
    return 0, st.cast or 0, st.p
  end
  local wait = math.max(0, s.ready - E.t)
  local pool = Recall.Pool(s.src)
  if wait > 0 or (E.charges[pool] and E.charges[pool] <= 0) then E.res.recalls[#E.res.recalls + 1] = i end
  if E.charges[pool] then E.charges[pool] = E.charges[pool] - 1 end
  s.ready = E.t + wait + s.src.cast + (s.src.cd or 0)
  local dest = st.bindDest and E.bind or E.arrivals[tostring(st.via)] or st.p
  return wait, s.src.cast, dest
end

-- The XP of a step at the state's level: a visit, each member's (FR-023: the kills with the rested bonus, the
-- turn-ins without), else its own. Adds to the totals of the evaluation; returns the XP, rested included.
function Simulate.Gain(P, E, st)
  local members = st.kind == "dungeon" and st.members or { st }
  local total = 0
  for _, m in ipairs(members) do
    local xp = XP.Step(E.state, m.kind, Objectives.XP(P, m, E.state.level))
    if m.kind == "turnin" then E.res.questXP = E.res.questXP + xp else E.res.mobXP = E.res.mobXP + xp end
    total = total + xp
  end
  return total
end

-- Whether a pick-up of the step (a visit: of its members) comes below its quest's required level (FR-006).
function Simulate.BelowLevel(P, st, level)
  for _, m in ipairs(st.kind == "dungeon" and st.members or { st }) do
    local q = m.kind == "take" and P.quests[m.quest]
    if q and not q.inLog and (q.reqLevel or 0) > level then return true end
  end
  return false
end

-- Evaluates the route (route[1] the start) from the character's state. Per step i: point, endAt, travel,
-- onSpot, wait, xp (rested included), level (reached after it), net (of the leg to it), bind (before it), leg
-- ({ from, to, net, level } when walked or ridden). total = Σ travel + onSpot + wait (FR-004); xp, questXP,
-- mobXP, levelAtEnd; feasible: no pick-up below its level, every order rule met (Order.Valid), no teleport
-- broken (recalls: their indices). Counts one evaluation of ctx.
function Simulate.Evaluate(P, route, ctx)
  Context.Count(ctx)
  local pl = P.player
  local res = { point = { pl.pos }, endAt = { 0 }, travel = { 0 }, onSpot = { 0 }, wait = { 0 }, xp = { 0 },
    level = { pl.level }, net = {}, bind = {}, leg = {}, recalls = {}, below = {}, questXP = 0, mobXP = 0 }
  local bind, arrivals = Recall.Bind(P)
  local sources, charges = Simulate.Sources(P)
  local E = { res = res, t = 0, bind = bind, arrivals = arrivals, sources = sources, charges = charges,
    state = { level = pl.level, xp = pl.xp or 0, need = pl.xpMax, rested = pl.rested or 0 } }
  local known = {}
  for id in pairs(P.known) do known[id] = true end
  local net = P.net0
  local banNet = P.ban and Network.Build(P.W, known, P.speed, P.ban)
  local pos = pl.pos
  for i = 2, #route do
    local st, level = route[i], E.state.level
    res.net[i], res.bind[i] = banNet or net, E.bind
    if Simulate.BelowLevel(P, st, level) then res.below[#res.below + 1] = i end
    local wait, travel, onSpot, point
    if st.kind == "hearth" then
      wait, travel, point = Simulate.Teleport(E, i, st)
      onSpot = 0
    else
      local c
      c, travel, onSpot = Objectives.Choose(P, banNet or net, level, pos, st)
      res.leg[i] = { from = pos, to = c.p, net = banNet or net, level = level }
      banNet, point, wait = nil, c.p, 0
    end
    E.t = E.t + wait + travel + onSpot
    pos = point
    if st.kind == "bind" then E.bind = point end
    if st.kind == "fm" and st.node and not known[st.node] then
      known[st.node] = true
      net = Network.Build(P.W, known, P.speed)
    end
    local gain = Simulate.Gain(P, E, st)
    XP.LevelUp(E.state, gain, P.xpTable, pl.maxLevel)
    res.point[i], res.endAt[i], res.travel[i], res.onSpot[i], res.wait[i] = point, E.t, travel, onSpot, wait
    res.xp[i], res.level[i] = gain, E.state.level
  end
  res.total, res.levelAtEnd, res.xpTotal = E.t, E.state.level, res.questXP + res.mobXP
  res.feasible = #res.below == 0 and #res.recalls == 0 and Order.Valid(P, route)
  return res
end

-- The route of a core (no teleport) with its teleports (Recall.Add) and its evaluation: the teleports found
-- broken once the times moved are removed, 4 passes at most (spec 003 FR-042).
function Simulate.Run(P, core, ctx)
  local base = Simulate.Evaluate(P, core, ctx)
  local route = Recall.Add(P, core, base)
  if route == core then return base, core end
  for _ = 1, 4 do
    local res = Simulate.Evaluate(P, route, ctx)
    if #res.recalls == 0 then return res, route end
    local drop, r = {}, {}
    for _, i in ipairs(res.recalls) do drop[i] = true end
    for i, st in ipairs(route) do
      if not drop[i] then r[#r + 1] = st end
    end
    route = r
  end
  return Simulate.Evaluate(P, route, ctx), route
end

-- The value of an evaluated route: its total time, math.huge when it breaks a rule (FR-005: no penalty).
function Simulate.Value(res)
  return res.feasible and res.total or math.huge
end

RouteSolver.Simulate = Simulate
