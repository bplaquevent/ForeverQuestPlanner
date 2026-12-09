-- Adaptive following (specs/005-adaptive-following): one search per situation, US2.
local A = dofile("tests/adaptive/support.lua")
local M = A.M

describe("FR-004 a search per situation", function()
  local function settled()
    local t = A.session(0)
    t.CP.AdaptCheck()
    assert.are.same({ 1, 1 }, { #t.improves, t.factsCalls })
    return t
  end
  local function moved(t, yards) t.pos.x = t.pos.x + yards end
  local function travel(t) return t.ns.K.ADAPT_MOVE * t.ns.TravelSpeed() end

  it("does not search again where it did, then when moved by ten seconds of travel, with the facts kept", function()
    local t = settled()
    t.CP.AdaptCheck()
    assert.are.equal(1, #t.improves)
    moved(t, travel(t) - 1)
    t.CP.AdaptCheck()
    assert.are.equal(1, #t.improves)
    moved(t, 2)
    t.CP.AdaptCheck()
    assert.are.same({ 2, 1 }, { #t.improves, t.factsCalls })
  end)
  it("searches again, the facts read again, when the list changes", function()
    local t = settled()
    t.State.customToken = (t.State.customToken or 0) + 1
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("does it when the saved plan is another table", function()
    local t = settled()
    M.freeze(t.Geo, M.gameStep("take", 2, 6000), M.gameStep("turnin", 2, 6500), M.gameStep("take", 1, 0),
      M.gameStep("turnin", 1, 300))
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("does it when a step is done (the plan table stays the same)", function()
    local t = settled()
    t.route[2].done = true
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("does it when the character's level changes", function()
    local t = settled()
    t.env.UnitLevel = function() return 31 end
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("does it when the ways back change", function()
    local t = settled()
    t.Geo.RecallChanged = function() return true, "cooldown" end
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("counts a plan adopted at this place as a search, the facts read again after a move", function()
    local t = settled()
    t.Geo.AdoptPlan({ { kind = "start", p = M.pt(0), work = 0 }, M.gameStep("take", 1, 0) },
      { total = 0, levels = { 30, 30 } })
    t.CP.AdaptCheck()
    assert.are.equal(1, #t.improves)
    moved(t, travel(t) + 1)
    t.CP.AdaptCheck()
    assert.are.same({ 2, 2 }, { #t.improves, t.factsCalls })
  end)
  it("searches at an arrival even when little moved (forced)", function()
    local t = settled()
    t.CP.AdaptCheck(true)
    assert.are.same({ 2, 1 }, { #t.improves, t.factsCalls })
  end)
end)
