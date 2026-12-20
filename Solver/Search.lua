-- Forever Quest Planner: the search of the new solver (specs/004-solver-rewrite: US8, FR-005, FR-024,
-- FR-026): the shortest feasible route of the prepared problem P (Plan.Prepare) within the limits of ctx.
-- X, the search: P, ctx, opt (Search.New's values), the best route so far: core (no teleport), route,
-- res, value.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local Context, World, Network, Spots = RouteSolver.Context, RouteSolver.World, RouteSolver.Network, RouteSolver.Spots
local Order, Simulate = RouteSolver.Order, RouteSolver.Simulate

local Search = {}

-- A new search of P within ctx, with its tuning (spec 003 FR-045, FR-047).
function Search.New(P, ctx)
  return { P = P, ctx = ctx, value = math.huge, opt = {
    MAX_SEGMENT = 6,  -- longest block of steps moved at once
    FM_SEARCH = 2500, -- yards: an unknown flight master this close to a step is tried
    FM_NEAR = 500,    -- yards: an unknown flight master this close to a step is activated, whatever the cost
    LNS_ROUNDS = 30,  -- destroy and rebuild attempts
    LNS_SHARE = 30,   -- % of the quests removed by a random destruction
    LNS_NOISE = 0.3,  -- rebuilds: random factor on the costs
  } }
end

-- The point a step is reckoned at before its evaluation: its first place (Spots.Candidates), else its p.
function Search.Point(st)
  local c = st.points and Spots.Candidates(st)[1]
  return c and c.p or st.p
end

-- Whether the route holds every placed step of P.
function Search.Complete(P, route)
  local n = 0
  for _, st in ipairs(route) do
    if st.ci and P.placed[st.ci] == st then n = n + 1 end
  end
  return n == #P.placed
end

-- route becomes the best one when complete, meeting the order rules, and shorter by more than 10⁻⁶ s
-- (spec 003 FR-046); its teleports added by Simulate.Run.
function Search.Try(X, route)
  if not (Search.Complete(X.P, route) and Order.Valid(X.P, route)) then return false end
  local res, r = Simulate.Run(X.P, route, X.ctx)
  local v = Simulate.Value(res)
  if v < X.value - 1e-6 then
    X.core, X.route, X.res, X.value = route, r, res, v
    return true
  end
  return false
end

-- The route of the steps whose keys are these, in that order, start first (spec 005: the saved order of the
-- Roadbook): every placed step once, and the flight paths to activate and the binds it holds (Search.ExtraKey) of
-- P's world; nil when a key is missing, unknown or repeated, or a placed step is missing.
function Search.Order(P, keys)
  local byKey = {}
  for _, st in ipairs(P.placed) do
    if st.key then byKey[st.key] = st end
  end
  for _, fm in ipairs(P.world.fms or {}) do
    if fm.node and not P.known[fm.node] then byKey[Search.ExtraKey("fm", fm.node)] = Search.FlightPathStep(fm) end
  end
  for _, inn in ipairs(P.world.inns or {}) do byKey[Search.ExtraKey("bind", inn.p)] = Search.BindStep(inn) end
  local core, seen, placed = { P.start }, {}, 0
  for _, key in ipairs(keys) do
    local st = byKey[key]
    if not st or seen[key] then return nil end
    seen[key] = true
    if st.ci then placed = placed + 1 end
    core[#core + 1] = st
  end
  if placed ~= #P.placed then return nil end
  return core
end

-- The saved order of P.incumbent (spec 005), when its keys match and it meets the rules, becomes the best
-- route if it beats the search's; X.incumbentValue is its time (nil when infeasible). false when it does not
-- exist or cannot be used.
function Search.Incumbent(X)
  local core = X.P.incumbent and Search.Order(X.P, X.P.incumbent)
  if not (core and Search.Complete(X.P, core) and Order.Valid(X.P, core)) then return false end
  local value = Simulate.Value((Simulate.Run(X.P, core, X.ctx)))
  if value == math.huge then return false end
  X.incumbentValue = value
  Search.Try(X, core)
  return true
end

-- Travel estimate for the construction: the starting network and level.
function Search.QuickTravel(P, a, b)
  return Network.Travel(P.W, P.net0, P.player.level, a, b)
end

-- v times a random factor between 1 and 1 + noise; v without noise.
function Search.Noisy(v, ctx, noise)
  if not noise then return v end
  return v * (1 + noise * (Context.Random(ctx, 1000) - 1) / 1000)
end

-- The places to insert step s in route r, after one of r[lo..hi] and never before a glued step, cheapest
-- first: { { i, cost } } (the travel added, Search.QuickTravel, with noise).
function Search.Slots(P, r, s, lo, hi, ctx, noise)
  local out, p = {}, Search.Point(s)
  for i = lo, hi do
    local b = r[i + 1]
    if not (b and b.ci and P.rules.glue[b.ci]) then
      local a = Search.Point(r[i])
      local d = Search.QuickTravel(P, a, p)
      if b then d = d + Search.QuickTravel(P, p, Search.Point(b)) - Search.QuickTravel(P, a, Search.Point(b)) end
      out[#out + 1] = { i = i, cost = Search.Noisy(d, ctx, noise) }
    end
  end
  table.sort(out, function(x, y) return x.cost < y.cost or (x.cost == y.cost and x.i < y.i) end)
  return out
end

-- The cheapest slot of s (Search.Slots) where a pick-up keeps its required level (research R4): checked by
-- an evaluation only when s holds a pick-up above the character's level. nil when none.
function Search.CheapestSlot(X, r, s, lo, hi, noise)
  local P = X.P
  local slots = Search.Slots(P, r, s, lo, hi, X.ctx, noise)
  if not Simulate.BelowLevel(P, s, P.player.level) then return slots[1] end
  for _, slot in ipairs(slots) do
    local c = {}
    for k = 1, slot.i do c[k] = r[k] end
    c[#c + 1] = s
    local res = Simulate.Evaluate(P, c, X.ctx)
    if #res.below == 0 then return slot end
  end
  return nil
end

-- The route r completed by every placed step missing from it: each time the step of the cheapest slot
-- among those whose rules allow a place (Order.Range); a step with no slot keeping its level waits. Always
-- completes (FR-026). Returns the route and the quests of the steps that found no place (FR-010).
function Search.Construct(X, r, noise)
  local P = X.P
  local route, placed = {}, {}
  for i, st in ipairs(r) do
    route[i] = st
    if st.ci then placed[st.ci] = true end
  end
  local remaining = {}
  for _, st in ipairs(P.placed) do
    if not placed[st.ci] then remaining[#remaining + 1] = st end
  end
  while #remaining > 0 do
    local pos = {}
    for i, st in ipairs(route) do
      if st.ci then pos[st.ci] = i end
    end
    local best
    for ri, s in ipairs(remaining) do
      local lo, hi = Order.Range(P.rules, s, pos, #route)
      local slot = lo and Search.CheapestSlot(X, route, s, lo, hi, noise)
      if slot and (not best or slot.cost < best.cost) then best = { ri = ri, i = slot.i, cost = slot.cost } end
    end
    if not best then break end
    table.insert(route, best.i + 1, table.remove(remaining, best.ri))
  end
  local stuck, seen = {}, {}
  for _, s in ipairs(remaining) do
    for _, m in ipairs(s.members or { s }) do
      if m.quest and not seen[m.quest] then
        seen[m.quest] = true
        stuck[#stuck + 1] = m.quest
      end
    end
  end
  return route, stuck
end

-- Whether a step stays: not of a quest gone, not a visit gone.
function Search.Kept(st, gone, visitGone)
  return not (st.quest and gone[st.quest]) and not visitGone[st]
end

-- The route without the steps of the quests drop ({ [id] = true }), then without the steps whose rules
-- are no longer met (their quest too; a dungeon visit alone). Teleports, binds and flight masters stay.
function Search.Without(P, route, drop)
  local gone, visitGone = {}, {}
  for id in pairs(drop) do gone[id] = true end
  local changed = true
  while changed do
    changed = false
    local r, pos = {}, {}
    for _, st in ipairs(route) do
      if Search.Kept(st, gone, visitGone) then
        r[#r + 1] = st
        if st.ci then pos[st.ci] = #r end
      end
    end
    for _, st in ipairs(r) do
      if st.ci and not Order.Range(P.rules, st, pos, #r) then
        if st.quest then gone[st.quest] = true else visitGone[st] = true end
        changed = true
      end
    end
  end
  local out = {}
  for _, st in ipairs(route) do
    if Search.Kept(st, gone, visitGone) then out[#out + 1] = st end
  end
  return out
end

-- Moves: each tries changes of the best route (Search.Try), checks the limit before each, and tells whether
-- one was kept.

-- Blocks of 1 to MAX_SEGMENT steps moved elsewhere in the route.
function Search.MoveRelocate(X)
  local any = false
  for len = 1, X.opt.MAX_SEGMENT do
    local i = 2
    while i + len - 1 <= #X.core and not Context.Out(X.ctx) do
      local seg, rest = {}, {}
      for k, st in ipairs(X.core) do
        if k >= i and k < i + len then seg[#seg + 1] = st else rest[#rest + 1] = st end
      end
      local moved = false
      for j = 1, #rest do
        if j ~= i - 1 and not Context.Out(X.ctx) then
          local c = {}
          for k = 1, j do c[k] = rest[k] end
          for _, st in ipairs(seg) do c[#c + 1] = st end
          for k = j + 1, #rest do c[#c + 1] = rest[k] end
          if Search.Try(X, c) then
            moved, any = true, true
            break
          end
        end
      end
      if not moved then i = i + 1 end
    end
  end
  return any
end

-- Each step of the route tried without what without(i, step) takes out (nil: it stays).
function Search.TryRemovals(X, without)
  local any = false
  local i = 2
  while i <= #X.core and not Context.Out(X.ctx) do
    local c = without(X.core, i, X.core[i])
    if c and Search.Try(X, c) then any = true else i = i + 1 end
  end
  return any
end

-- The route without its step i when it is a bind or a flight master (steps added by the search); else nil.
function Search.WithoutExtra(core, i, st)
  if st.kind ~= "bind" and st.kind ~= "fm" then return nil end
  local c = {}
  for k, x in ipairs(core) do
    if k ~= i then c[#c + 1] = x end
  end
  return c
end

-- A bind or a flight master removed.
function Search.MoveRemoveExtras(X)
  return Search.TryRemovals(X, Search.WithoutExtra)
end

-- The flight masters not known at the start and not in the route: { fm } (the facts' world.fms).
function Search.UnknownFlightMasters(X)
  local known, inCore, out = X.P.known, {}, {}
  for _, st in ipairs(X.core) do
    if st.kind == "fm" then inCore[st.node] = true end
  end
  for _, fm in ipairs(X.P.world.fms or {}) do
    if fm.node and not known[fm.node] and not inCore[fm.node] then out[#out + 1] = fm end
  end
  return out
end

-- The step activating a flight master (near: added by the final pass).
function Search.FlightPathStep(fm, near)
  return { kind = "fm", node = fm.node, points = { fm.p }, near = near, title = fm.name, fm = fm }
end

-- The step binding the hearthstone at an inn (spec 003 FR-044).
function Search.BindStep(inn)
  return { kind = "bind", points = { inn.p }, inn = inn, title = inn.name }
end

-- The key of a step the search adds, in a saved order (spec 005): a flight path activated (ref: its node) or a
-- bind (ref: the inn's point). The other steps carry their own key.
function Search.ExtraKey(kind, ref)
  if kind == "fm" then return "fm:" .. tostring(ref) end
  return string.format("bind:%s:%.0f,%.0f", tostring(ref.c), ref.x, ref.y)
end

-- Whether flight masters may be added (the setting, spec 003 FR-045).
function Search.FlightDetours(P)
  return not P.k.noFMDetour
end

-- The route with st inserted after its step i.
function Search.InsertAt(core, i, st)
  local r = {}
  for k = 1, i do r[k] = core[k] end
  r[#r + 1] = st
  for k = i + 1, #core do r[#r + 1] = core[k] end
  return r
end

-- The index of the step of the route nearest p, and its distance.
function Search.NearestStep(core, p)
  local bi, bd = nil, math.huge
  for i, st in ipairs(core) do
    local d = World.Dist(Search.Point(st), p)
    if d and d < bd then bi, bd = i, d end
  end
  return bi, bi and bd
end

-- An unknown flight master within FM_SEARCH yards of a step, activated right after it.
function Search.MoveFlightMasters(X)
  if not Search.FlightDetours(X.P) then return false end
  local any = false
  for _, fm in ipairs(Search.UnknownFlightMasters(X)) do
    if Context.Out(X.ctx) then break end
    local i, d = Search.NearestStep(X.core, fm.p)
    if i and d <= X.opt.FM_SEARCH and Search.Try(X, Search.InsertAt(X.core, i, Search.FlightPathStep(fm))) then
      any = true
    end
  end
  return any
end

-- Binding at an inn (spec 003 FR-044): only with a teleport to the bind point; an inn 60 yd or more from
-- the bind point, tried after each step within INN_DETOUR yards of it.
function Search.MoveBinds(X)
  local P = X.P
  local bindSource = false
  for _, src in ipairs(P.world.recall or {}) do
    if src.bind then bindSource = true end
  end
  if not bindSource then return false end
  local any = false
  for _, inn in ipairs(P.world.inns or {}) do
    local same = World.Dist(inn.p, P.world.bind)
    if not (same and same < 60) then
      local st = Search.BindStep(inn)
      for i, s in ipairs(X.core) do
        if Context.Out(X.ctx) then return any end
        local d = World.Dist(Search.Point(s), inn.p)
        if d and d <= P.k.INN_DETOUR and Search.Try(X, Search.InsertAt(X.core, i, st)) then
          any = true
          break
        end
      end
    end
  end
  return any
end

-- The moves tried in turn until none improves the route or the limit is reached. Returns the rounds.
function Search.Local(X)
  local rounds, improved = 0, true
  while improved and not Context.Out(X.ctx) do
    rounds, improved = rounds + 1, false
    for _, move in ipairs({ "MoveRelocate", "MoveRemoveExtras", "MoveFlightMasters", "MoveBinds" }) do
      if not Context.Out(X.ctx) and Search[move](X) then improved = true end
    end
  end
  return rounds
end

-- The quests of the route (a visit: its members') and their steps: ids in order, steps by id.
function Search.RouteQuests(X)
  local steps, ids = {}, {}
  for _, st in ipairs(X.core) do
    for _, m in ipairs(st.members or { st }) do
      local id = st.ci and m.quest
      if id then
        if not steps[id] then
          steps[id] = {}
          ids[#ids + 1] = id
        end
        table.insert(steps[id], st)
      end
    end
  end
  table.sort(ids)
  return ids, steps
end

-- Destroy and rebuild (spec 003 FR-047): LNS_ROUNDS times, the quests of a random zone or LNS_SHARE % of
-- them at random taken out, the route rebuilt with noise on the costs; a better one kept and improved
-- (Search.Local). Returns the rebuilds kept.
function Search.Rebuild(X)
  local kept = 0
  for it = 1, X.opt.LNS_ROUNDS do
    if Context.Out(X.ctx) then break end
    local ids, steps = Search.RouteQuests(X)
    if #ids == 0 then break end
    local zone = it % 2 == 1 and World.ZoneId(X.P.W, Search.Point(steps[ids[Context.Random(X.ctx, #ids)]][1])) or nil
    local drop = {}
    for _, id in ipairs(ids) do
      if zone then
        for _, st in ipairs(steps[id]) do
          if World.ZoneId(X.P.W, Search.Point(st)) == zone then drop[id] = true end
        end
      else
        drop[id] = Context.Random(X.ctx, 100) <= X.opt.LNS_SHARE or nil
      end
    end
    local c = Search.Construct(X, Search.Without(X.P, X.core, drop), X.opt.LNS_NOISE)
    if Search.Try(X, c) then
      kept = kept + 1
      Search.Local(X)
    end
  end
  return kept
end

-- The final pass (spec 004 FR-024, spec 003 FR-045): each unknown flight master within FM_NEAR yards of a
-- step goes where the route's value suffers least, kept even when the route gets longer; the limit is
-- checked before each (FR-026).
function Search.NearbyFlightMasters(X)
  local P = X.P
  if not Search.FlightDetours(P) then return end
  for _, fm in ipairs(Search.UnknownFlightMasters(X)) do
    if Context.Out(X.ctx) then return end
    local st = Search.FlightPathStep(fm, true)
    local best
    for i, s in ipairs(X.core) do
      local d = World.Dist(Search.Point(s), fm.p)
      local c = d and d <= X.opt.FM_NEAR and Search.InsertAt(X.core, i, st)
      if c and Order.Valid(P, c) then
        local res, route = Simulate.Run(P, c, X.ctx)
        local v = Simulate.Value(res)
        if v < math.huge and (not best or v < best.value) then
          best = { core = c, route = route, res = res, value = v }
        end
      end
    end
    if best then X.core, X.route, X.res, X.value = best.core, best.route, best.res, best.value end
  end
end

-- The search of P (spec 003 FR-047): construction (always whole), local moves, destroy and rebuild, the
-- final flight-master pass. Returns X; X.stuck: the quests whose steps found no place (then no route).
function Search.Run(P, ctx)
  local X = Search.New(P, ctx)
  local core, stuck = Search.Construct(X, { P.start })
  if #stuck > 0 then
    X.stuck = stuck
    return X
  end
  X.core = core
  X.res, X.route = Simulate.Run(P, core, ctx)
  X.value = Simulate.Value(X.res)
  Search.Incumbent(X)
  Search.Local(X)
  X.rebuilt = Search.Rebuild(X)
  Search.NearbyFlightMasters(X)
  if X.incumbentValue then X.kept = X.value >= X.incumbentValue - 1e-6 end
  return X
end

RouteSolver.Search = Search
