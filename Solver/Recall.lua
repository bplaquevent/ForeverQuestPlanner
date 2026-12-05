-- Forever Quest Planner: teleports and binds of the new solver (specs/004-solver-rewrite: US6; spec 003
-- FR-042, FR-043). P is the prepared problem: world (the facts' world), W, k, steps.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local Network = RouteSolver.Network

local Recall = {}

-- What a teleport's charges are counted on: its reagent, shared by the spells using it, else the teleport.
function Recall.Pool(src)
  return src.reagent or tostring(src.key)
end

-- The bind point of the facts at the start, and each teleport's arrival ({ [key] = point }): the bind point
-- for the hearthstone, else its own arrival (observed, else the spell's destination: given by the game,
-- spec 003 FR-043). A teleport with no arrival known has none.
function Recall.Bind(P)
  local world = P.world or {}
  local bind, arrivals = world.bind, {}
  for _, src in ipairs(world.recall or {}) do
    arrivals[tostring(src.key)] = src.bind and bind or src.p
  end
  return bind, arrivals
end

-- The route with its teleports (spec 003 FR-042), base being its evaluation without them, per step i:
-- endAt[i], travel[i], level[i], net[i] (the network of the leg to i), bind[i] (the bind point before i),
-- point[i] (the place chosen). On each leg, each teleport's gain is its travel saved: the leg's travel less
-- the cast and the travel from its arrival; the gains of HEARTH_MIN_GAIN at least are taken in order, one
-- per leg, never before a glued step, ready at the departure, with charges left, two uses of one teleport
-- its cooldown and cast apart. A teleport step: { kind = "hearth", via, bindDest, p, cast, gain, title }.
function Recall.Add(P, route, base)
  local sources = (P.world or {}).recall or {}
  local _, arrivals = Recall.Bind(P)
  local cands = {}
  for i = 2, #route do
    if not route[i].glue then
      for _, src in ipairs(sources) do
        local dest = src.bind and base.bind[i] or arrivals[tostring(src.key)]
        if dest then
          local gain = base.travel[i] - (src.cast + Network.Travel(P.W, base.net[i], base.level[i - 1], dest,
            base.point[i]))
          if gain >= P.k.HEARTH_MIN_GAIN then
            cands[#cands + 1] = { i = i, t = base.endAt[i - 1], gain = gain, src = src, dest = dest }
          end
        end
      end
    end
  end
  if #cands == 0 then return route end
  table.sort(cands, function(a, b) return a.gain > b.gain end)
  local byLeg, chosen, used = {}, {}, {}
  for _, c in ipairs(cands) do
    local src, pool = c.src, Recall.Pool(c.src)
    local ok = not byLeg[c.i] and c.t >= (src.ready or 0) and (not src.charges or (used[pool] or 0) < src.charges)
    for _, o in ipairs(ok and chosen or {}) do
      if o.src == src and math.abs(c.t - o.t) < (src.cd or 0) + src.cast then ok = false end
    end
    if ok then
      chosen[#chosen + 1] = c
      byLeg[c.i] = c
      used[pool] = (used[pool] or 0) + 1
    end
  end
  local out = { route[1] }
  for i = 2, #route do
    local c = byLeg[i]
    if c then
      out[#out + 1] = { kind = "hearth", via = c.src.key, bindDest = c.src.bind or nil, p = c.dest, cast = c.src.cast,
        gain = c.gain, title = c.src.name }
    end
    out[#out + 1] = route[i]
  end
  return out
end

RouteSolver.Recall = Recall
