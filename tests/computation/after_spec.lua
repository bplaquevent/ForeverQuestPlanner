-- Roadbook computation, after the search: what the route shows and the steps done kept (spec 003:
-- FR-049 and FR-050).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

describe("FR-049 XP and total shown [OQ-006]", function()
  it("shows each step's XP without the rested bonus, the total time, the boardings on the way", function()
    local _, ns = M.session()
    local Geo = ns.Geo
    Geo.KnownNodes = function() return {}, 0 end
    Geo.AddTransportStops = function(_, route, _, levels)
      table.insert(route, 3, { kind = "travel", p = pt(150), task = { title = "boat" } })
      table.insert(levels, 3, levels[2])
      return route, levels
    end
    local obj = { kind = "obj", p = pt(100), task = { id = 1, title = "q1" } }
    local turnin = { kind = "turnin", p = pt(200), task = { id = 1, title = "q1" } }
    local P = { player = { pos = pt(0), level = 30, speed = 7 }, world = { recall = {} } }
    local res = { rawXP = { 0, 120, 450 }, stepXP = { 0, 240, 450 }, at = { 0, 100, 200 }, time = 200,
      levels = { 30, 30, 30 }, legs = {}, xp = 570, mobXP = 120 }
    local route, info = Geo.FromSolver(P, { M.start(), { src = obj }, { src = turnin } }, res)
    assert.are.equal(120, obj.xp)
    assert.are.equal(450, turnin.xp)
    assert.are.equal(200, info.total)
    assert.are.equal("travel", route[3].kind)
    assert.are.equal(100, route[3].at)
  end)
end)

describe("FR-050 steps done kept", function()
  it("keeps the steps done first, the new steps after the last one done", function()
    local _, ns = M.session()
    local Geo = ns.Geo
    local s = { kind = "start", p = pt(0) }
    local A = M.gameStep("take", 1, 100, { at = 100 })
    local B = M.gameStep("take", 2, 300, { at = 300 })
    local C = M.gameStep("take", 3, 500, { at = 50 })
    local D = M.gameStep("take", 4, 600, { at = 120 })
    local info = {}
    local route = Geo.KeepDone({ route = { s, A, B }, info = { levels = { 30, 30, 30 } } },
      function(st) return st == A end, { s, C, D }, { total = 120, levels = { 30, 30, 30 } }, info)
    assert.are.same({ s, A, C, D }, route)
    assert.are.same({ 150, 220, 220 }, { C.at, D.at, info.total })
    assert.is_true(A.done)
  end)
end)
