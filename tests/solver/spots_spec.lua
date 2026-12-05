-- Hunting spots of the new solver (specs/004-solver-rewrite: US4, research R6; spec 003 FR-024, FR-028).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Spots = RS.Spots
local pt = M.pt

-- n spawns around (x, 0), 10 yd apart.
local function group(x, n)
  local out = {}
  for i = 1, n do out[i] = pt(x + (i - 1) * 10, 0) end
  return out
end

describe("Spots.Build", function()
  it("groups the spawns within 100 yd, 3 at least, the most populated first", function()
    local spots = Spots.Build({ { spawns = group(0, 3) }, { spawns = group(1000, 5) }, { spawns = { pt(5000) } } })
    assert.are.equal(2, #spots)
    assert.are.same({ 5, 1020, 3 }, { spots[1].n, spots[1].p.x, spots[2].n })
    assert.are.equal(30, spots[2].r)
  end)
  it("puts the spawns of several monsters together, none on two continents", function()
    local spots = Spots.Build({ { spawns = { pt(0), pt(10) } }, { spawns = { pt(20), pt(0, 0, 2), pt(10, 0, 2) } } })
    assert.are.equal(1, #spots)
    assert.are.equal(3, spots[1].n)
    assert.are.same({}, Spots.Build(nil))
  end)
end)

describe("Spots.Factor", function()
  it("follows the spot's size, × 1.3 when more kills are needed than it holds", function()
    assert.are.same({ 0.75, 1, 1.25, 1.6 }, { Spots.Factor({ n = 15 }, 1), Spots.Factor({ n = 8 }, 1),
      Spots.Factor({ n = 4 }, 1), Spots.Factor({ n = 3 }) })
    assert.near(1.3, Spots.Factor({ n = 8 }, 9), 1e-9)
  end)
end)

describe("Spots.Candidates", function()
  it("offers the 8 most populated spots of a kill or a loot", function()
    local spawns = {}
    for i = 1, 10 do
      for _, p in ipairs(group(i * 1000, 3 + i)) do spawns[#spawns + 1] = p end
    end
    local step = { kind = "obj", points = { pt(0) }, objective = { kind = "loot", monsters = { { spawns = spawns } } } }
    local c = Spots.Candidates(step)
    assert.are.equal(8, #c)
    assert.are.equal(13, c[1].spot.n)
    assert.are.equal(c, Spots.Candidates(step))
  end)
  it("offers the points without spots, and for an escort or another step", function()
    local points = { pt(0), pt(500) }
    local c = Spots.Candidates({ kind = "obj", points = points, objective = { kind = "kill", monsters = {} } })
    assert.are.same({ points[1], points[2] }, { c[1].p, c[2].p })
    assert.is_nil(c[1].spot)
    local escort = { kind = "obj", escort = true, points = points,
      objective = { kind = "kill", monsters = { { spawns = group(0, 5) } } } }
    assert.are.equal(2, #Spots.Candidates(escort))
    assert.are.equal(1, #Spots.Candidates({ kind = "turnin", points = { pt(9) } }))
    assert.are.same({}, Spots.Candidates({ kind = "skill" }))
  end)
end)
