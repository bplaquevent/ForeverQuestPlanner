-- Adaptive following (specs/005-adaptive-following): the check of the saved order, US1.
local A = dofile("tests/adaptive/support.lua")
local M = A.M

describe("FR-001 the saved order is compared with a better one from the position", function()
  it("gives the solver the keys of the steps to come in saved order, from the player's position", function()
    local t = A.session(6000)
    t.route[1 + 1].done = true -- the first step is done: left out
    table.insert(t.route, 4, { kind = "travel", p = M.pt(10), work = 0 })
    t.Geo.Freeze(t.route, { count = 1, xp = 0, total = 0, levels = { 30, 30, 30, 30, 30, 30 }, custom = true })
    t.CP.AdaptCheck(true)
    assert.are.equal(1, #t.improves)
    assert.are.same({ "turnin:2", "take:1", "turnin:1" }, t.improves[1].keys)
    assert.are.equal(6000, t.improves[1].P.player.pos.x)
    assert.are.equal(6000, t.improves[1].P.start.p.x)
  end)
  it("is not made for a step saved without key (Roadbook of 0.1.1)", function()
    local t = A.session(0)
    t.route[3].key = nil
    t.CP.AdaptCheck(true)
    assert.are.equal(0, #t.improves)
  end)
  it("takes a dungeon visit by its key", function()
    local t = A.session(0)
    t.route[3] = M.gameStep("dungeon", 7, 100, { key = "dungeon:7#1", task = { dungeon = 7, members = {} } })
    assert.are.same({ "take:2", "dungeon:7#1", "take:1", "turnin:1" }, t.CP.AdaptKeys())
  end)
  it("takes the flight paths and binds to come, never a transport or a teleport", function()
    local t = A.session(0)
    local Plan = t.ns.RouteSolver.Plan
    table.insert(t.route, 3, { kind = "fm", p = M.pt(6200), work = 0, fmHub = { node = 4 }, task = { title = "fm" } })
    table.insert(t.route, 4, { kind = "bind", p = M.pt(6300), bindP = M.pt(6300), work = 0,
      task = { title = "bind", bind = true } })
    table.insert(t.route, 5, { kind = "travel", p = M.pt(10), work = 0, task = { title = "boat" } })
    table.insert(t.route, 6, { kind = "hearth", p = M.pt(0), work = 0, task = { title = "hearth" } })
    t.Geo.Freeze(t.route, { count = 1, xp = 0, total = 0, levels = { 30, 30, 30, 30, 30, 30, 30, 30, 30 },
      custom = true })
    assert.are.same({ "take:2", Plan.ExtraKey("fm", 4), Plan.ExtraKey("bind", M.pt(6300)), "turnin:2", "take:1",
      "turnin:1" }, t.CP.AdaptKeys())
    t.Geo.Frozen().route[3].fmHub = nil
    assert.is_nil(t.CP.AdaptKeys())
  end)
end)

describe("FR-001 no check on a boat or a zeppelin", function()
  it("waits while the position moves faster than the player can, and checks at the arrival", function()
    local t = A.session(0)
    local now = 0
    t.env.GetTime = function() return now end
    t.CP.AdaptCheck()
    assert.are.equal(1, #t.improves)
    now, t.pos.x = 3, 90 -- 30 yd/s: aboard
    t.CP.AdaptCheck()
    assert.are.equal(1, #t.improves)
    t.CP.AdaptCheck(true) -- the arrival
    assert.are.equal(2, #t.improves)
    now, t.pos.x = 13, 160 -- the player's speed again
    t.CP.AdaptCheck()
    assert.are.equal(3, #t.improves)
  end)
end)

describe("FR-002 a gain of 30 s computes the Roadbook again", function()
  it("does it from 30 s, not below", function()
    local t = A.session(0, { saved = 129, best = 100, evaluations = 9 })
    t.CP.AdaptCheck(true)
    assert.are.equal(0, #t.replans)
    t = A.session(0, { saved = 130, best = 100, evaluations = 9 })
    t.CP.AdaptCheck(true)
    assert.are.equal(1, #t.replans)
    assert.is_true(t.replans[1].opts.adapt)
    assert.is_truthy(t.replans[1].msg:find(t.ns.FormatTime(30), 1, true))
  end)
  it("counts an order that cannot be done now as a gain when a feasible one exists", function()
    local t = A.session(0, { saved = math.huge, best = 50, evaluations = 9 })
    t.CP.AdaptCheck(true)
    assert.are.equal(1, #t.replans)
    assert.are.equal(t.ns.L["Faster order found: "], t.replans[1].msg)
  end)
  it("does nothing when no order is feasible, or the keys do not match", function()
    local t = A.session(0, { saved = math.huge, best = math.huge, evaluations = 9 })
    t.CP.AdaptCheck(true)
    assert.are.equal(0, #t.replans)
    t = A.session(0)
    t.ns.RouteSolver.Plan.Improve = function() return nil, "mismatch" end
    t.CP.AdaptCheck(true)
    assert.are.equal(0, #t.replans)
  end)
  it("keeps the saved plan and says so when the recompute finds nothing better", function()
    local t = A.session(0)
    local Geo, CP = t.Geo, t.CP
    local plan = Geo.Frozen()
    local cb
    Geo.RequestPlan = function(f) cb = f end
    local focused = 0
    CP.FocusNext = function() focused = focused + 1 end
    CP.Recompute(true, { opts = { adapt = true } })
    assert.is_function(cb)
    cb({ { kind = "start", p = M.pt(0) }, M.gameStep("take", 1, 0) }, nil, { kept = true })
    assert.are.equal(plan, Geo.Frozen())
    assert.are.equal(1, M.chat(t.log, t.ns.L["No faster order found: the Roadbook stays as it is."]))
    assert.are.equal(0, focused)
    assert.is_nil(t.State.computing)
  end)
  it("adopts the new plan otherwise", function()
    local t = A.session(0)
    local Geo, CP = t.Geo, t.CP
    local plan = Geo.Frozen()
    local cb
    Geo.RequestPlan = function(f) cb = f end
    local focused = 0
    CP.FocusNext = function() focused = focused + 1 end
    CP.Recompute(true, { opts = { adapt = true } })
    cb({ { kind = "start", p = M.pt(0), work = 0 }, M.gameStep("take", 1, 0) }, nil, { total = 0, levels = { 30, 30 } })
    assert.are_not.equal(plan, Geo.Frozen())
    assert.are.equal(1, M.chat(t.log, t.ns.L["Roadbook computed."]))
    assert.are.equal(1, focused)
  end)
end)
