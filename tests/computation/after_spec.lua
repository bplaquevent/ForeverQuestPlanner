-- Roadbook computation, after the search: what the route shows and the steps done kept (spec 003:
-- FR-049 and FR-050).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

describe("FR-049 XP and total shown [004 FR-023]", function()
  it("shows each step's XP (rested included), the total time, the boardings on the way", function()
    local _, ns = M.session()
    local Geo = ns.Geo
    Geo.KnownNodes = function() return {}, 0 end
    local tg = { kind = "kill", name = "wolf", ref = "npc:5" }
    local task = { id = 1, title = "q1", xp = 450, targets = { tg }, remaining = { { tg = tg, count = 4 } } }
    local facts = M.facts({ world = { recall = {} } })
    local out = { total = 200, xp = 570, mobXP = 120, route = {
      { step = M.step("obj", 1, 100, { target = 1, key = "obj:1:npc:5" }), point = pt(100), endAt = 100,
        onSpot = 40, xp = 120, level = 30, legs = {} },
      { step = M.step("turnin", 1, 200), point = pt(200), endAt = 200, onSpot = 10, xp = 450, level = 30,
        legs = { { mode = "boat", from = pt(150), to = pt(190), fromName = "A", toName = "B" } } } } }
    local route, info = Geo.FromSolver(facts, out, { [1] = task })
    assert.are.same({ "start", "obj", "travel", "turnin" }, { route[1].kind, route[2].kind, route[3].kind,
      route[4].kind })
    assert.are.same({ 120, 4, "obj:1:npc:5", 40 }, { route[2].xp, route[2].r.count, route[2].key, route[2].work })
    assert.are.same({ 450, 200, 100 }, { route[4].xp, info.total, route[3].at })
    assert.is_true(#task.stops == 2 and task.stops[1] == route[2] and task.stops[2] == route[4])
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
