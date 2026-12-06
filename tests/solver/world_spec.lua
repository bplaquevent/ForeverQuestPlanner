-- The world of the new solver (specs/004-solver-rewrite: US3).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local World = RS.World
local pt = M.pt

local function build(fields) return World.Build(fields or {}, M.facts().settings) end

describe("World.Dist", function()
  it("is the straight distance, none across continents", function()
    assert.are.equal(500, World.Dist(pt(0, 0), pt(300, 400)))
    assert.is_nil(World.Dist(pt(0), pt(0, 0, 2)))
    assert.is_nil(World.Dist(nil, pt(0)))
  end)
end)

describe("World.DecodeGrid", function()
  it("gives each cell its zone, none for 0", function()
    local g = World.DecodeGrid({ cell = 100, ix0 = -1, iy0 = 2, rows = { "0*1,7*2", "8*3" } })
    assert.are.same({ [0] = 7, [1] = 7 }, g.rows[2])
    assert.are.same({ [-1] = 8, [0] = 8, [1] = 8 }, g.rows[3])
  end)
end)

describe("World.Build", function()
  it("indexes the flight nodes and keeps the edges between known nodes", function()
    local W = build({ nodes = { { id = 1, p = pt(0) }, { id = 2, p = pt(100) } },
      edges = { { 1, 2, 100 }, { 1, 9, 50 } }, grid = { ["1"] = { cell = 100, ix0 = 0, iy0 = 0, rows = { "5*1" } } } })
    assert.are.equal(100, W.nodes[2].p.x)
    assert.are.same({ { 2, 100 } }, W.edges[1])
    assert.are.equal(5, W.grid[1].rows[0][0])
    assert.are.equal(M.facts().settings.PATH_FACTOR, W.k.PATH_FACTOR)
  end)
end)

describe("World.ZoneId", function()
  it("reads the game's zone, else the grid's", function()
    assert.are.equal(3, World.ZoneId(build({ zoneAt = function() return 3 end }), pt(0)))
    local W = build({ grid = { [1] = { cell = 100, ix0 = 0, iy0 = 0, rows = { "5*1,6*1" } } } })
    assert.are.same({ 5, 6 }, { World.ZoneId(W, pt(50, 50)), World.ZoneId(W, pt(150, 50)) })
    assert.is_nil(World.ZoneId(W, pt(50, 250)))
    assert.is_nil(World.ZoneId(W, pt(50, 50, 2)))
  end)
end)

describe("World.ShortestPaths", function()
  it("finds the shortest ways and their first point", function()
    local inf = math.huge
    local D = { { 0, 1, inf }, { 1, 0, 1 }, { inf, 1, 0 } }
    local nxt = { { 1, 2, 3 }, { 1, 2, 3 }, { 1, 2, 3 } }
    World.ShortestPaths(D, nxt, 3)
    assert.are.same({ 2, 2 }, { D[1][3], nxt[1][3] })
  end)
end)

describe("World.PassGraph", function()
  it("joins the passes bordering the same zone, per continent, cached", function()
    local W = build({ passes = { { c = 1, x = 0, y = 0, a = 1, b = 2 }, { c = 1, x = 300, y = 400, a = 2, b = 3 },
      { c = 1, x = 900, y = 0, a = 4, b = 5 }, { c = 2, x = 0, y = 0, a = 1, b = 2 } } })
    local g = World.PassGraph(W, 1)
    assert.are.equal(3, #g.pts)
    assert.are.equal(500, g.D[1][2])
    assert.are.equal(math.huge, g.D[1][3])
    assert.are.same({ 1, 2 }, g.byZone[2])
    assert.are.equal(g, World.PassGraph(W, 1))
  end)
end)
