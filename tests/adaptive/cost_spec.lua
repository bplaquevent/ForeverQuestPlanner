-- Adaptive following (specs/005-adaptive-following): the cost of the check, US2.
local A = dofile("tests/adaptive/support.lua")

describe("FR-005 spread over frames, measured", function()
  it("runs through Geo.RunSliced, the solver pausing with Geo.Yield, within its limits", function()
    local t = A.session(0)
    local runs, RunSliced = 0, t.Geo.RunSliced
    t.Geo.RunSliced = function(...) runs = runs + 1 return RunSliced(...) end
    t.CP.AdaptCheck(true)
    local ctx = t.improves[1].ctx
    assert.are.equal(1, runs)
    assert.are.equal(t.Geo.Yield, ctx.pause)
    assert.are.same({ t.ns.K.ADAPT_TIME, t.ns.K.ADAPT_EVALS }, { ctx.maxTime, ctx.maxEvals })
  end)
  it("reads the game once for two checks at different places", function()
    local t = A.session(0)
    t.CP.AdaptCheck(true)
    t.pos.x = 5000
    t.CP.AdaptCheck()
    assert.are.same({ 2, 1 }, { #t.improves, t.factsCalls })
    assert.are.equal(5000, t.improves[2].P.player.pos.x)
  end)
  it("writes one trace line per search with its elapsed time and gain", function()
    local t = A.session(0, { saved = 50, best = 20, evaluations = 7 })
    local lines = {}
    t.Geo.Trace = function(kind, text) if kind == "adapt" then lines[#lines + 1] = text end end
    t.CP.AdaptCheck(true)
    assert.are.equal(1, #lines)
    assert.is_truthy(lines[1]:find(" ms", 1, true))
    assert.is_truthy(lines[1]:find("gain", 1, true))
  end)
  it("leaves the saved plan untouched when a computation takes over meanwhile", function()
    local t = A.session(0)
    t.Geo.Facts = function() coroutine.yield() return A.facts() end
    local plan = t.Geo.Frozen()
    t.CP.AdaptCheck(true)
    t.State.co = {} -- a computation of the list started
    t.tick()
    assert.are.same({ 0, 0 }, { #t.improves, #t.replans })
    assert.are.equal(plan, t.Geo.Frozen())
  end)
end)
