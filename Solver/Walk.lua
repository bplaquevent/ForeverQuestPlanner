-- Forever Quest Planner: walks of the new solver (specs/004-solver-rewrite: US3): their way through the
-- passes (spec 003 FR-020), their danger checked on every straight piece (FR-011) and slowing that piece
-- only (FR-012).

local _, ns = ...
local RouteSolver = ns.RouteSolver
local World = RouteSolver.World

local Walk = {}

-- Walking distance from a to b (nil: other continent) and the passes it goes through, in order: straight
-- under PASS_MIN yards, in one zone, or when no passes join the zones.
function Walk.Way(W, a, b)
  local d = World.Dist(a, b)
  if not d or d < W.k.PASS_MIN then return d end
  local za, zb = World.ZoneId(W, a), World.ZoneId(W, b)
  if not (za and zb) or za == zb then return d end
  local g = World.PassGraph(W, a.c)
  local ia, ib = g.byZone[za], g.byZone[zb]
  if not (ia and ib) then return d end
  local best, bi, bj = math.huge, nil, nil
  for _, i in ipairs(ia) do
    local di = World.Dist(a, g.pts[i])
    for _, j in ipairs(ib) do
      local v = di + g.D[i][j] + World.Dist(g.pts[j], b)
      if v < best then best, bi, bj = v, i, j end
    end
  end
  if not bi then return d end
  local way, i = { g.pts[bi] }, bi
  while i ~= bj do
    i = g.nxt[i][bj]
    way[#way + 1] = g.pts[i]
  end
  return best, way
end

-- The straight pieces of the walk a -> b: { a, b, len } each, whatever their length, and whether it goes
-- through passes; nil when there is no way on foot.
function Walk.Pieces(W, a, b)
  local d, way = Walk.Way(W, a, b)
  if not d then return nil end
  local pieces, p = {}, a
  for m = 1, (way and #way or 0) + 1 do
    local q = way and way[m] or b
    pieces[#pieces + 1] = { a = p, b = q, len = World.Dist(p, q) }
    p = q
  end
  return pieces, way ~= nil
end

-- The highest zone minimum level of a piece, read at its start and at 25, 50, 75 and 100 % of it (spec 004
-- FR-011), and that zone; nil when no zone there has a level. Kept in the piece.
function Walk.Worst(W, piece)
  if piece.worst ~= nil then return piece.worst or nil, piece.worstZone end
  local p, q, worst, zone = piece.a, piece.b, nil, nil
  for _, f in ipairs({ 0, 0.25, 0.5, 0.75, 1 }) do
    local id = World.ZoneId(W, { c = p.c, x = p.x + (q.x - p.x) * f, y = p.y + (q.y - p.y) * f })
    local z = W.zones[id or 0]
    if z and z.min and (not worst or z.min > worst) then worst, zone = z.min, id end
  end
  piece.worst, piece.worstZone = worst or false, zone
  return worst, zone
end

-- A piece is dangerous at `level` when a zone it crosses has its minimum level above level + DANGER_MARGIN.
function Walk.Dangerous(W, piece, level)
  local worst = Walk.Worst(W, piece)
  return worst ~= nil and worst > level + W.k.DANGER_MARGIN
end

-- The walk a -> b, independent of the speed and the level: { pieces, factor } (PASS_PATH_FACTOR through
-- passes, else PATH_FACTOR), or false when there is no way. Cached by pair of points (shared objects).
function Walk.Shape(W, a, b)
  W.walkCache = W.walkCache or setmetatable({}, { __mode = "k" })
  local row = W.walkCache[a]
  if not row then
    row = {}
    W.walkCache[a] = row
  end
  local e = row[b]
  if e == nil then
    local pieces, passes = Walk.Pieces(W, a, b)
    e = pieces and { pieces = pieces, factor = passes and W.k.PASS_PATH_FACTOR or W.k.PATH_FACTOR } or false
    row[b] = e
  end
  return e
end

-- Length of the walk a -> b: its pieces × the path factor (spec 003 FR-020); nil when there is no way.
function Walk.Length(W, a, b)
  local e = Walk.Shape(W, a, b)
  if not e then return nil end
  local len = 0
  for _, piece in ipairs(e.pieces) do len = len + piece.len end
  return len * e.factor
end

-- Time of the walk a -> b at `speed` for a character of `level`: each piece's length × the path factor,
-- × DANGER_FACTOR for a dangerous piece only (spec 004 FR-012); math.huge across continents.
function Walk.Cost(W, a, b, speed, level)
  local e = Walk.Shape(W, a, b)
  if not e then return math.huge end
  local len = 0
  for _, piece in ipairs(e.pieces) do
    len = len + piece.len * (Walk.Dangerous(W, piece, level) and W.k.DANGER_FACTOR or 1)
  end
  return len * e.factor / speed
end

RouteSolver.Walk = Walk
