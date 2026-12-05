-- Forever Quest Planner: hunting spots of the new solver (specs/004-solver-rewrite: US4, research R6), made
-- from the monsters' spawns of the facts (spec 003 FR-024).

local _, ns = ...
local RouteSolver = ns.RouteSolver
local World = RouteSolver.World

local Spots = {}

Spots.RADIUS = 100 -- yards: a spawn joins the nearest group whose centre is this close
Spots.MIN = 3      -- spawns of a spot, at least
Spots.MAX = 8      -- spots offered to the search: the most populated

-- Spots of the monsters (facts' objective.monsters): groups of spawns within RADIUS of their centre,
-- MIN at least, each placed at its spawn nearest the centre: { p, n, r }, the most populated first.
function Spots.Build(monsters)
  local clusters = {}
  for _, m in ipairs(monsters or {}) do
    for _, w in ipairs(m.spawns or {}) do
      local best, bd
      for _, cl in ipairs(clusters) do
        local d = World.Dist(cl, w)
        if d and d <= Spots.RADIUS and (not bd or d < bd) then best, bd = cl, d end
      end
      if best then
        best.pts[#best.pts + 1] = w
        local n = #best.pts
        best.x, best.y = best.x + (w.x - best.x) / n, best.y + (w.y - best.y) / n
      else
        clusters[#clusters + 1] = { c = w.c, x = w.x, y = w.y, pts = { w } }
      end
    end
  end
  local spots = {}
  for _, cl in ipairs(clusters) do
    if #cl.pts >= Spots.MIN then
      local center, cd, rad = nil, nil, 0
      for _, w in ipairs(cl.pts) do
        local d = World.Dist(w, cl)
        if not cd or d < cd then center, cd = w, d end
        if d > rad then rad = d end
      end
      spots[#spots + 1] = { p = center, n = #cl.pts, r = math.max(rad, 30) }
    end
  end
  table.sort(spots, function(a, b) return a.n > b.n end)
  return spots
end

-- Time factor at a spot: close monsters, less walking between fights; × 1.3 when more kills are needed than
-- the spot holds (spec 003 FR-028).
function Spots.Factor(spot, kills)
  local n = spot.n
  local f = (n >= 15 and 0.75) or (n >= 8 and 1) or (n >= 4 and 1.25) or 1.6
  if kills and kills > n then f = f * 1.3 end
  return f
end

-- The places where an objective step can be done: { p, spot } each. A kill or a loot (not an escort): the
-- MAX most populated spots when its monsters make any; otherwise, and for any other step, its points.
-- Kept in the step.
function Spots.Candidates(step)
  if step.cands then return step.cands end
  local o, out = step.objective, {}
  if o and (o.kind == "kill" or o.kind == "loot") and not step.escort then
    local spots = Spots.Build(o.monsters)
    for i = 1, math.min(#spots, Spots.MAX) do out[i] = { p = spots[i].p, spot = spots[i] } end
  end
  if #out == 0 then
    for i, p in ipairs(step.points or {}) do out[i] = { p = p } end
  end
  step.cands = out
  return out
end

RouteSolver.Spots = Spots
