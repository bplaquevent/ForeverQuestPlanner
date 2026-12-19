-- The transport network of the new solver (specs/004-solver-rewrite: US3; spec 003 FR-023 to FR-026).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local World, Network = RS.World, RS.Network
local pt = M.pt

-- The world and the network (known nodes of the world, 7 yd/s) of these world fields.
local function net(fields, ban, speed)
  local facts = M.facts({ world = fields or {} })
  local W = World.Build(facts.world, facts.settings)
  return W, Network.Build(W, Network.KnownStart(facts), speed or 7, ban), facts
end

local function nodes(middleKnown)
  return { nodes = { { id = 1, name = "A", p = pt(0), known = true },
    { id = 2, name = "B", p = pt(3000), known = true },
    { id = 3, name = "C", p = pt(1500), known = middleKnown } } }
end

local boat = { docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(20000) } }, links = { { 1, 2, "boat" } } }

describe("Network.Near", function()
  it("is within r yards on one continent", function()
    assert.is_true(Network.Near(pt(0), pt(150), 200))
    assert.is_false(Network.Near(pt(0), pt(250), 200))
    assert.is_false(Network.Near(pt(0), pt(0, 0, 2), 200))
  end)
end)

describe("Network.BanKey", function()
  it("names a skipped transport, nothing without one", function()
    assert.are.equal("", Network.BanKey(nil))
    assert.are.equal("#flight1:150:0-", Network.BanKey({ mode = "flight", from = pt(150) }))
  end)
end)

describe("Network.PointKey", function()
  it("is the continent and rounded coordinates", function()
    assert.are.equal("1:150:3", Network.PointKey(pt(150.4, 2.6)))
    assert.are.equal("-", Network.PointKey(nil))
  end)
end)

describe("Network.KnownKey", function()
  it("is the sorted ids", function()
    assert.are.equal("1,3,7", Network.KnownKey({ [7] = true, [1] = true, [3] = true }))
  end)
end)

describe("Network.FlightDists", function()
  it("flies over known nodes only", function()
    local f = nodes(false)
    f.edges = { { 1, 3, 1500 }, { 3, 2, 1500 }, { 1, 2, 4000 } }
    local W = World.Build(f, M.facts().settings)
    assert.are.same({ [1] = 0, [2] = 4000 }, Network.FlightDists(W, 1, { [1] = true, [2] = true }))
    local all = { [1] = true, [2] = true, [3] = true }
    assert.are.same({ [1] = 0, [2] = 3000, [3] = 1500 }, Network.FlightDists(W, 1, all))
  end)
  it("takes the flight of a class flight point alone (spec 006 FR-003)", function()
    local f = nodes(true)
    f.nodes[1].dialogue = true
    f.edges = { { 1, 3, 1500 }, { 3, 2, 1500 }, { 3, 1, 1500 } }
    local W = World.Build(f, M.facts().settings)
    local all = { [1] = true, [2] = true, [3] = true }
    assert.are.same({ [1] = 0, [3] = 1500 }, Network.FlightDists(W, 1, all))
    assert.are.same({ [3] = 0, [2] = 1500, [1] = 1500 }, Network.FlightDists(W, 3, all))
    f.edges = { { 2, 1, 1500 }, { 1, 3, 1500 } }
    W = World.Build(f, M.facts().settings)
    assert.are.same({ [2] = 0, [1] = 1500 }, Network.FlightDists(W, 2, all)) -- never on through it
  end)
end)

describe("Network.KnownStart", function()
  it("is the nodes known in the facts", function()
    assert.are.same({ [1] = true, [2] = true }, Network.KnownStart({ world = nodes(false) }))
    assert.are.same({}, Network.KnownStart({ world = {} }))
  end)
end)

describe("Network.Build", function()
  it("links the hubs by flights and lines, cached", function()
    local f = nodes(true)
    f.edges = { { 1, 2, 3000 } }
    local W, n = net(f)
    assert.are.equal(3, #n.hubs)
    assert.near(130, n.ride[1][2], 1e-9)
    assert.are.equal("flight", n.how[1][2])
    assert.are.equal(n, Network.Build(W, { [1] = true, [2] = true, [3] = true }, 7))
    local _, nb = net(boat)
    assert.are.same({ 180, "boat" }, { nb.ride[1][2], nb.how[1][2] })
    assert.is_nil(nb.ride[2][1])
  end)
  it("keeps the zone levels its walks cross", function()
    local f = nodes(true)
    f.zones, f.zoneAt = { [1] = { min = 20 }, [2] = { min = 40 } }, function(p) return p.x < 1000 and 1 or 2 end
    local _, n = net(f)
    assert.are.same({ 40 }, n.levels)
  end)
end)

describe("Network.Paths", function()
  it("walks, flies or sails, a dangerous walk slower; shared by the levels alike", function()
    local f = nodes(true)
    f.edges = { { 1, 2, 3000 } }
    f.zones, f.zoneAt = { [1] = { min = 40 } }, function() return 1 end
    local W, n = net(f)
    local p = Network.Paths(W, n, 30)
    assert.are.same({ "flight", "walk" }, { p.via[1][2], p.via[1][3] })
    assert.near(1500 * 1.35 * 1.5 / 7, p.D[1][3], 1e-9)
    assert.are.equal(p, Network.Paths(W, n, 31))
    assert.near(1500 * 1.35 / 7, Network.Paths(W, n, 38).D[1][3], 1e-9)
  end)
  it("has no walk across continents", function()
    local W, n = net({ docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(0, 0, 2) } } })
    local p = Network.Paths(W, n, 30)
    assert.are.equal(math.huge, p.D[1][2])
    assert.is_nil(p.via[1][2])
  end)
end)

describe("Network.NearHubs", function()
  it("gives the 3 hubs nearest a point of its continent, cached", function()
    local docks = {}
    for i, x in ipairs({ -100, -110, -120, 130, 20130 }) do docks[i] = { name = "d" .. i, p = pt(x) } end
    docks[6] = { name = "far", p = pt(0, 0, 2) }
    local W, n = net({ docks = docks })
    local p = pt(0)
    assert.are.same({ 1, 2, 3 }, Network.NearHubs(W, n, p))
    assert.are.equal(Network.NearHubs(W, n, p), Network.NearHubs(W, n, p))
  end)
end)

describe("Network.Route", function()
  it("flies between known flight points: length / 30 + 30", function()
    local f = nodes(true)
    f.edges = { { 1, 2, 3000 } }
    local W, n = net(f)
    assert.near(130, Network.Route(W, pt(0), pt(3000), n, 30), 1e-9)
    assert.near(157, Network.Route(W, pt(-70), pt(3070), n, 30), 1e-9)
  end)
  it("takes a line in 180 s, one way", function()
    local W, n = net(boat)
    assert.near(180, Network.Route(W, pt(0), pt(20000), n, 30), 1e-9)
    assert.near(3857.143, Network.Route(W, pt(20000), pt(0), n, 30), 1e-3)
  end)
  it("costs 480 s with no way, 0 without a point", function()
    local W, n = net()
    assert.are.equal(480, Network.Route(W, pt(0), pt(0, 0, 2), n, 30))
    assert.are.equal(0, Network.Route(W, nil, pt(0), n, 30))
  end)
end)

describe("Network.Travel", function()
  it("is the route's time, cached by level and points", function()
    local W, n = net(boat)
    local a, b = pt(0), pt(20000)
    assert.near(180, Network.Travel(W, n, 30, a, b), 1e-9)
    assert.are.equal(180, n.travel[30][a][b])
    assert.near(180, Network.Travel(W, n, 30, a, b), 1e-9)
    assert.are.equal(0, Network.Travel(W, n, 30, a, a))
  end)
end)

describe("Network.Legs", function()
  it("gives the boardings: a flight over the known points, a line", function()
    local f = { nodes = { { id = 1, name = "A", p = pt(0), known = true },
      { id = 2, name = "B", p = pt(3000), known = true },
      { id = 3, name = "C", p = pt(6000), known = true } }, edges = { { 1, 2, 3000 }, { 2, 3, 3000 } },
      docks = { { name = "d1", p = pt(6100) }, { name = "d2", p = pt(30000) } }, links = { { 1, 2, "boat" } } }
    local W, n = net(f)
    local legs = Network.Legs(W, n, 30, pt(0), pt(30000))
    assert.are.equal(2, #legs)
    assert.are.same({ "flight", "A", "C", 6000 }, { legs[1].mode, legs[1].fromName, legs[1].toName, legs[1].to.x })
    assert.are.same({ "boat", "d1", "d2" }, { legs[2].mode, legs[2].fromName, legs[2].toName })
    assert.are.same({}, Network.Legs(W, n, 30, pt(0), pt(100)))
  end)
  it("gives two flights through a class flight point's destination (spec 006 FR-003)", function()
    local f = { nodes = { { id = 1, name = "A", p = pt(0), known = true, dialogue = true },
      { id = 2, name = "B", p = pt(3000), known = true },
      { id = 3, name = "C", p = pt(6000), known = true } }, edges = { { 1, 2, 3000 }, { 2, 3, 3000 } } }
    local W, n = net(f)
    local legs = Network.Legs(W, n, 30, pt(0), pt(6000))
    assert.are.same({ "A", "B", "B", "C" }, { legs[1].fromName, legs[1].toName, legs[2].fromName, legs[2].toName })
  end)
end)

describe("FR-026 skipped transport banned", function()
  local flights = { nodes = { { id = 1, p = pt(0), known = true }, { id = 2, p = pt(3000), known = true } },
    edges = { { 1, 2, 3000 }, { 2, 1, 3000 } } }
  it("bans the flights from within 200 yd", function()
    local W, n = net(flights, { mode = "flight", from = pt(150) })
    assert.near(578.571, Network.Route(W, pt(0), pt(3000), n, 30), 1e-3)
    assert.near(130, Network.Route(W, pt(3000), pt(0), n, 30), 1e-9)
    W, n = net(flights, { mode = "flight", from = pt(250) })
    assert.near(130, Network.Route(W, pt(0), pt(3000), n, 30), 1e-9)
  end)
  it("bans the line whose two docks are within 200 yd", function()
    local W, n = net(boat, { mode = "boat", from = pt(150), to = pt(20150) })
    assert.near(3857.143, Network.Route(W, pt(0), pt(20000), n, 30), 1e-3)
    W, n = net(boat, { mode = "boat", from = pt(150), to = pt(20250) })
    assert.near(180, Network.Route(W, pt(0), pt(20000), n, 30), 1e-9)
  end)
end)
