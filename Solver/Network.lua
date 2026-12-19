-- Forever Quest Planner: the transport network of the new solver (specs/004-solver-rewrite: US3; spec 003
-- FR-023 to FR-026): flight points known and docks, the direct links between them (walk, flight, line), the
-- shortest ways at a character level, and the cheapest leg between two points.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local World, Walk = RouteSolver.World, RouteSolver.Walk

local Network = {}

Network.BAN_RADIUS = 200 -- yards: a skipped transport's points
local WEAK = { __mode = "k" }

function Network.Near(a, b, r)
  local d = World.Dist(a, b)
  return d ~= nil and d < r
end

-- A point -> stable key ("-" without a point).
function Network.PointKey(p)
  return p and string.format("%s:%.0f:%.0f", tostring(p.c), p.x or 0, p.y or 0) or "-"
end

-- A transport skipped by the player (facts' ban = { mode, from, to }) -> stable key.
function Network.BanKey(ban)
  if not ban then return "" end
  return "#" .. tostring(ban.mode) .. Network.PointKey(ban.from) .. Network.PointKey(ban.to)
end

-- Set of known flight nodes -> stable key.
function Network.KnownKey(known)
  local ids = {}
  for id in pairs(known) do ids[#ids + 1] = id end
  table.sort(ids)
  return table.concat(ids, ",")
end

-- Flight lengths from node `from` to every node reachable over `known` nodes only (Dijkstra). The flight of a class
-- flight point (`dialogue`) is taken alone, from its own node only (spec 006 FR-003).
function Network.FlightDists(W, from, known)
  local dist, done = { [from] = 0 }, {}
  local m, md = from, 0
  local single = W.nodes[from] and W.nodes[from].dialogue -- a class flight, offered by a dialogue
  while m do
    done[m] = true
    for _, e in ipairs(W.edges[m] or {}) do
      local to = e[1]
      local alone = single or W.nodes[m].dialogue or W.nodes[to].dialogue
      if known[to] and not done[to] and not (alone and m ~= from) then
        local nd = md + e[2]
        if not dist[to] or nd < dist[to] then dist[to] = nd end
      end
    end
    m, md = nil, nil
    for id, d in pairs(dist) do
      if not done[id] and (not md or d < md) then m, md = id, d end
    end
  end
  return dist
end

-- Known flight nodes at the start: the facts' world.
function Network.KnownStart(facts)
  local known = {}
  for _, n in ipairs(facts.world.nodes or {}) do if n.known then known[n.id] = true end end
  return known
end

-- Transport network with the flight nodes `known`: hubs (flight points, docks) and the direct links
-- between them: the flight or the line (ride, how); the walks are costed at a level by Network.Paths.
-- levels: every zone minimum level a walk between hubs crosses (the levels where the danger changes).
-- A skipped transport (ban) is left out (spec 003 FR-026). Cached by known nodes, speed and ban.
function Network.Build(W, known, speed, ban)
  local key = Network.KnownKey(known) .. "@" .. speed .. Network.BanKey(ban)
  local net = W.nets[key]
  if net then return net end
  local k = W.k
  local hubs, ids = {}, {}
  for id in pairs(known) do if W.nodes[id] then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    hubs[#hubs + 1] = { kind = "taxi", name = W.nodes[id].name, p = W.nodes[id].p, node = id }
  end
  local dockIndex = {}
  for i, d in ipairs(W.docks) do
    hubs[#hubs + 1] = { kind = "dock", name = d.name, p = d.p }
    dockIndex[i] = #hubs
  end
  local n = #hubs
  local ride, how, levels, seen = {}, {}, {}, {}
  for i = 1, n do
    ride[i], how[i] = {}, {}
    local a = hubs[i]
    local banned = ban and ban.mode == "flight" and a.node and Network.Near(a.p, ban.from, Network.BAN_RADIUS)
    local fd = a.node and not banned and Network.FlightDists(W, a.node, known) or nil
    for j = 1, n do
      if i ~= j then
        local b = hubs[j]
        local shape = Walk.Shape(W, a.p, b.p)
        for _, piece in ipairs(shape and shape.pieces or {}) do
          local w = Walk.Worst(W, piece)
          if w and not seen[w] then
            seen[w] = true
            levels[#levels + 1] = w
          end
        end
        local len = fd and b.node and fd[b.node]
        if len then ride[i][j], how[i][j] = len / k.FLIGHT_SPEED + k.FLIGHT_OVERHEAD, "flight" end
      end
    end
  end
  for _, l in ipairs(W.links) do
    local i, j = dockIndex[l[1]], dockIndex[l[2]]
    local banned = ban and ban.mode ~= "flight" and i and j and Network.Near(hubs[i].p, ban.from, Network.BAN_RADIUS)
      and Network.Near(hubs[j].p, ban.to, Network.BAN_RADIUS)
    if i and j and i ~= j and not banned and k.TRANSPORT_TIME < (ride[i][j] or math.huge) then
      ride[i][j], how[i][j] = k.TRANSPORT_TIME, l[3]
    end
  end
  table.sort(levels)
  -- (weak keys: in game a network outlives the computations, points like the player's place do not)
  net = { key = key, hubs = hubs, ride = ride, how = how, levels = levels, paths = {}, speed = speed,
    near = setmetatable({}, WEAK), travel = {} }
  W.nets[key] = net
  return net
end

-- Shortest ways between the hubs at a character level (Floyd-Warshall): D[i][j] the times, nxt[i][j] the
-- first hub on the way, via[i][j] how the direct link is travelled ("walk", "flight" or the line's mode).
-- Shared by the levels finding the same zones dangerous.
function Network.Paths(W, net, level)
  local limit = level + W.k.DANGER_MARGIN
  local from = math.huge -- lowest zone minimum level that is dangerous
  for _, l in ipairs(net.levels) do
    if l > limit then from = l break end
  end
  local paths = net.paths[from]
  if paths then return paths end
  local n = #net.hubs
  local D, nxt, via = {}, {}, {}
  for i = 1, n do
    D[i], nxt[i], via[i] = {}, {}, {}
    for j = 1, n do
      nxt[i][j] = j
      if i == j then
        D[i][j] = 0
      else
        local best, mode = Walk.Cost(W, net.hubs[i].p, net.hubs[j].p, net.speed, level), nil
        if best < math.huge then mode = "walk" end
        local ride = net.ride[i][j]
        if ride and ride < best then best, mode = ride, net.how[i][j] end
        D[i][j], via[i][j] = best, mode
      end
    end
  end
  World.ShortestPaths(D, nxt, n)
  paths = { D = D, nxt = nxt, via = via }
  net.paths[from] = paths
  return paths
end

-- The K_HUBS hubs nearest a point of its continent (indices).
function Network.NearHubs(W, net, p)
  local cached = net.near[p]
  if cached then return cached end
  local list = {}
  for i, h in ipairs(net.hubs) do
    local d = World.Dist(h.p, p)
    if d then list[#list + 1] = { i = i, d = d } end
  end
  table.sort(list, function(a, b) return a.d < b.d end)
  local out = {}
  for m = 1, math.min(W.k.K_HUBS, #list) do out[m] = list[m].i end
  net.near[p] = out
  return out
end

-- Best way from a to b (spec 003 FR-025): the direct walk, or a walk to a hub, the network, a walk from a
-- hub; CROSS_CONTINENT with no way. Returns the time and the way through the network, if taken:
-- { i, j (hubs of departure and arrival), nxt, via }.
function Network.Route(W, a, b, net, level)
  if not a or not b then return 0, nil end
  local speed = net.speed
  local best = (a.c == b.c) and Walk.Cost(W, a, b, speed, level) or math.huge
  local choice
  if #net.hubs > 0 then
    local paths = Network.Paths(W, net, level)
    -- Walk from each arrival hub to b: computed once, it does not depend on the departure hub.
    local hb, wb = Network.NearHubs(W, net, b), {}
    for m, j in ipairs(hb) do wb[m] = Walk.Cost(W, net.hubs[j].p, b, speed, level) end
    for _, i in ipairs(Network.NearHubs(W, net, a)) do
      local wa = Walk.Cost(W, a, net.hubs[i].p, speed, level)
      if wa < best then
        for m, j in ipairs(hb) do
          local v = wa + paths.D[i][j] + wb[m]
          if v < best then best, choice = v, { i = i, j = j, nxt = paths.nxt, via = paths.via } end
        end
      end
    end
  end
  if best == math.huge then best = W.k.CROSS_CONTINENT end
  return best, choice
end

-- Travel time a -> b on a network at a level, cached (points are shared objects).
function Network.Travel(W, net, level, a, b)
  if a == b then return 0 end
  local byLevel = net.travel[level]
  if not byLevel then
    byLevel = setmetatable({}, WEAK)
    net.travel[level] = byLevel
  end
  local row = byLevel[a]
  if not row then
    row = {}
    byLevel[a] = row
  end
  local v = row[b]
  if v == nil then
    v = Network.Route(W, a, b, net, level)
    row[b] = v
  end
  return v
end

-- The boardings of the leg a -> b: { mode, from, to, fromName, toName } each. (A flight between two
-- hubs is already the whole flight over the known points: one take-off.)
function Network.Legs(W, net, level, a, b)
  local _, choice = Network.Route(W, a, b, net, level)
  local out = {}
  if not choice then return out end
  local hubs, cur = net.hubs, choice.i
  while cur ~= choice.j do
    local nx = choice.nxt[cur][choice.j]
    local mode = choice.via[cur][nx]
    if mode ~= "walk" then
      out[#out + 1] = { mode = mode, from = hubs[cur].p, to = hubs[nx].p, fromName = hubs[cur].name,
        toName = hubs[nx].name }
    end
    cur = nx
  end
  return out
end

RouteSolver.Network = Network
