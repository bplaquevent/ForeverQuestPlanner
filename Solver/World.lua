-- Forever Quest Planner: the world of the new solver (specs/004-solver-rewrite: US3), built once per
-- computation from the facts' world (data-model.md):
--   grid[c] = { cell, ix0, iy0, rows = { "zone*count,zone*count,…" } } (zone uiMapID, 0 = none), or zoneAt(p)
--   in game; zones[id] = { name, min, max }, passes = { { c, x, y, a, b } }, nodes = { { id, name, p, known } },
--   edges = { { from, to, length } }, docks = { { name, p } }, links = { { i, j, mode } }.

local _, ns = ...
local RouteSolver = ns.RouteSolver

local World = {}

-- Straight distance between two points, nil on two continents.
function World.Dist(a, b)
  if not a or not b or a.c ~= b.c then return nil end
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

-- The zone of each cell of a captured grid: rows[iy][ix] = zone.
function World.DecodeGrid(g)
  local rows = {}
  for r, s in ipairs(g.rows) do
    local row, ix = {}, g.ix0
    for id, n in s:gmatch("(%d+)%*(%d+)") do
      id, n = tonumber(id), tonumber(n)
      if id ~= 0 then
        for i = 0, n - 1 do row[ix + i] = id end
      end
      ix = ix + n
    end
    rows[g.iy0 + r - 1] = row
  end
  return { cell = g.cell, rows = rows }
end

-- The world W of the facts' world, with the settings k (data-model.md: settings).
function World.Build(world, k)
  local W = { k = k, grid = {}, zones = world.zones or {}, passes = world.passes or {}, nodes = {}, edges = {},
    docks = world.docks or {}, links = world.links or {}, passGraph = {}, nets = {}, zoneAt = world.zoneAt }
  for c, g in pairs(world.grid or {}) do W.grid[tonumber(c) or c] = World.DecodeGrid(g) end
  for _, n in ipairs(world.nodes or {}) do W.nodes[n.id] = n end
  for _, e in ipairs(world.edges or {}) do
    if W.nodes[e[1]] and W.nodes[e[2]] then
      W.edges[e[1]] = W.edges[e[1]] or {}
      table.insert(W.edges[e[1]], { e[2], e[3] })
    end
  end
  return W
end

-- Zone (uiMapID) at a world point: zoneAt (in game), else the captured grid; nil out of any zone.
function World.ZoneId(W, p)
  if W.zoneAt then return W.zoneAt(p) end
  local g = W.grid[p.c]
  if not g then return nil end
  local row = g.rows[math.floor(p.y / g.cell)]
  return row and row[math.floor(p.x / g.cell)] or nil
end

-- All the shortest paths between n points (Floyd-Warshall), in place: D[i][j] the lengths, nxt[i][j]
-- the first point on the way from i to j.
function World.ShortestPaths(D, nxt, n)
  for m = 1, n do
    local Dm = D[m]
    for i = 1, n do
      local dim = D[i][m]
      if dim < math.huge then
        local Di, Ni, nim = D[i], nxt[i], nxt[i][m]
        for j = 1, n do
          local v = dim + Dm[j]
          if v < Di[j] then Di[j], Ni[j] = v, nim end
        end
      end
    end
  end
end

-- Shortest ways between the passes of a continent: two passes are joined when they border the same zone
-- (a straight line across it). Cached in W.
function World.PassGraph(W, c)
  local g = W.passGraph[c]
  if g then return g end
  local pts, byZone = {}, {}
  for _, ps in ipairs(W.passes) do
    if ps.c == c then
      pts[#pts + 1] = ps
      for _, z in ipairs({ ps.a, ps.b }) do
        byZone[z] = byZone[z] or {}
        table.insert(byZone[z], #pts)
      end
    end
  end
  local n, D, nxt = #pts, {}, {}
  for i = 1, n do
    D[i], nxt[i] = {}, {}
    local p = pts[i]
    for j = 1, n do
      local q = pts[j]
      local shared = p.a == q.a or p.a == q.b or p.b == q.a or p.b == q.b
      D[i][j] = (i == j and 0) or (shared and World.Dist(p, q)) or math.huge
      nxt[i][j] = j
    end
  end
  World.ShortestPaths(D, nxt, n)
  g = { pts = pts, byZone = byZone, D = D, nxt = nxt }
  W.passGraph[c] = g
  return g
end

RouteSolver.World = World
