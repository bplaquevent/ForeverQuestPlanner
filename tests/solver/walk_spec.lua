-- Walks of the new solver (specs/004-solver-rewrite: US3, FR-011, FR-012; spec 003 FR-020).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local World, Walk = RS.World, RS.Walk
local pt = M.pt

local function build(fields) return World.Build(fields or {}, M.facts().settings) end

-- Zones 1 (x ≤ 500) and 2 joined by a pass at x = 500; zone levels given.
local function twoZones(min1, min2)
  return build({ zones = { [1] = { min = min1 }, [2] = { min = min2 } },
    zoneAt = function(p) return p.x <= 500 and 1 or 2 end,
    passes = { { c = 1, x = 500, y = 0, a = 1, b = 2 } } })
end

describe("Walk.Way", function()
  it("goes through the passes between zones, straight under 200 yd or in one zone", function()
    local W = twoZones()
    local d, way = Walk.Way(W, pt(0), pt(1000, 300))
    assert.near(500 + math.sqrt(500 * 500 + 300 * 300), d, 1e-9)
    assert.are.equal(500, way[1].x)
    assert.are.same({ 190 }, { Walk.Way(W, pt(400), pt(590)) })
    assert.are.same({ 300 }, { Walk.Way(W, pt(0), pt(300)) })
    assert.is_nil(Walk.Way(W, pt(0), pt(0, 0, 2)))
  end)
  it("stays straight when no pass joins the zones", function()
    local W = build({ zoneAt = function(p) return p.x < 500 and 1 or 2 end })
    assert.are.same({ 1000 }, { Walk.Way(W, pt(0), pt(1000)) })
    W = build({ zoneAt = function(p) return p.x < 500 and 1 or 2 end,
      passes = { { c = 1, x = 0, y = 900, a = 1, b = 3 } } })
    assert.are.same({ 1000 }, { Walk.Way(W, pt(0), pt(1000)) })
    assert.are.same({ 1000 }, { Walk.Way(build({ zoneAt = function() return nil end }), pt(0), pt(1000)) })
  end)
  it("follows several passes", function()
    local W = build({ zoneAt = function(p) return (p.x < 500 and 1) or (p.x < 1000 and 2) or 3 end,
      passes = { { c = 1, x = 500, y = 0, a = 1, b = 2 }, { c = 1, x = 1000, y = 0, a = 2, b = 3 } } })
    local d, way = Walk.Way(W, pt(0), pt(1500))
    assert.are.same({ 1500, 2 }, { d, #way })
  end)
end)

describe("Walk.Pieces", function()
  it("cuts the walk at the passes, whatever the length", function()
    local pieces, passes = Walk.Pieces(twoZones(), pt(0), pt(1000))
    assert.are.same({ 500, 500 }, { pieces[1].len, pieces[2].len })
    assert.is_true(passes)
    pieces, passes = Walk.Pieces(twoZones(), pt(0), pt(100))
    assert.are.same({ 1, 100 }, { #pieces, pieces[1].len })
    assert.is_false(passes)
    assert.is_nil(Walk.Pieces(twoZones(), pt(0), pt(0, 0, 2)))
  end)
end)

describe("Walk.Worst", function()
  it("reads the highest zone minimum level at the start and every quarter of the piece", function()
    local W = twoZones(30, 40)
    assert.are.equal(40, Walk.Worst(W, { a = pt(0), b = pt(600) }))
    assert.are.equal(30, Walk.Worst(W, { a = pt(0), b = pt(500) }))
    local piece = { a = pt(0), b = pt(100) }
    assert.is_nil(Walk.Worst(build(), piece))
    assert.is_false(piece.worst)
    assert.is_nil(Walk.Worst(build(), piece))
  end)
end)

describe("Walk.Dangerous", function()
  it("is a zone above the level + 2", function()
    local W = twoZones(30, 33)
    assert.is_true(Walk.Dangerous(W, { a = pt(0), b = pt(700) }, 30))
    assert.is_false(Walk.Dangerous(W, { a = pt(0), b = pt(700) }, 31))
    assert.is_false(Walk.Dangerous(build(), { a = pt(0), b = pt(700) }, 1))
  end)
end)

describe("FR-011 every piece checked for danger", function()
  it("checks pieces of 200 yd, and the start of a piece", function()
    local zones = { [1] = { min = 30 }, [2] = { min = 30 }, [3] = { min = 35 } }
    local W = build({ zones = zones, passes = { { c = 1, x = 200, y = 0, a = 1, b = 2 } },
      zoneAt = function(p) return (p.x <= 200 and 1) or (p.x >= 290 and p.x <= 310 and 3) or 2 end })
    local pieces = Walk.Pieces(W, pt(0), pt(400))
    assert.are.equal(2, #pieces)
    assert.is_false(Walk.Dangerous(W, pieces[1], 30))
    assert.is_true(Walk.Dangerous(W, pieces[2], 30))
    local W2 = build({ zones = { [1] = { min = 30 }, [2] = { min = 40 } },
      zoneAt = function(p) return p.x < 100 and 2 or 1 end })
    assert.is_true(Walk.Dangerous(W2, { a = pt(0), b = pt(700) }, 30))
  end)
end)

describe("Walk.Shape", function()
  it("is cached by pair of points, false without a way", function()
    local W, a, b = twoZones(), pt(0), pt(1000)
    local e = Walk.Shape(W, a, b)
    assert.are.equal(M.facts().settings.PASS_PATH_FACTOR, e.factor)
    assert.are.equal(e, Walk.Shape(W, a, b))
    assert.is_false(Walk.Shape(W, a, pt(0, 0, 2)))
  end)
end)

describe("Walk.Length", function()
  it("is × 1.35 straight, × 1.2 through passes (spec 003 FR-020)", function()
    assert.near(700 * 1.35, Walk.Length(build(), pt(0), pt(700)), 1e-9)
    assert.near(1000 * 1.2, Walk.Length(twoZones(), pt(0), pt(1000)), 1e-9)
    assert.is_nil(Walk.Length(build(), pt(0), pt(0, 0, 2)))
  end)
end)

describe("Walk.Cost", function()
  it("is the length over the speed, none across continents", function()
    assert.near(135, Walk.Cost(build(), pt(0), pt(700), 7, 30), 1e-9)
    assert.are.equal(math.huge, Walk.Cost(build(), pt(0), pt(0, 0, 2), 7, 30))
  end)
end)

describe("FR-012 only dangerous pieces slowed", function()
  it("multiplies the dangerous pieces only by 1.5", function()
    local W = twoZones(30, 40)
    assert.near((500 + 500 * 1.5) * 1.2 / 7, Walk.Cost(W, pt(0), pt(1000), 7, 30), 1e-9)
    assert.near(1.25, Walk.Cost(W, pt(0), pt(1000), 7, 30) / Walk.Cost(W, pt(0), pt(1000), 7, 40), 1e-9)
    local straight = build({ zones = { [1] = { min = 40 } }, zoneAt = function() return 1 end })
    assert.near(500 * 1.5 * 1.35 / 7, Walk.Cost(straight, pt(0), pt(500), 7, 30), 1e-9)
  end)
end)
