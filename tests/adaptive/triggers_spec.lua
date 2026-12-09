-- Adaptive following (specs/005-adaptive-following): when the check runs, US2.
local A = dofile("tests/adaptive/support.lua")
local H = dofile("tests/harness.lua")

describe("FR-003 every 3 s and at each arrival", function()
  it("is called by a ticker of K.ADAPT_TICK seconds", function()
    local tickers = {}
    local _, ns = H.login(nil, { ["Events.lua"] = function(_, env)
      env.C_Timer.NewTicker = function(interval, fn) tickers[#tickers + 1] = { interval = interval, fn = fn } end
    end })
    local checks = 0
    ns.CP.AdaptCheck = function() checks = checks + 1 end
    local ticker
    for _, tk in ipairs(tickers) do if tk.interval == ns.K.ADAPT_TICK then ticker = tk end end
    assert.is_truthy(ticker)
    ticker.fn()
    assert.are.equal(1, checks)
  end)
  it("is called once, K.ADAPT_DEBOUNCE s after the last arrival", function()
    local t = A.session(0)
    local afters, checks = {}, {}
    t.env.C_Timer.After = function(delay, fn) afters[#afters + 1] = { delay = delay, fn = fn } end
    t.CP.AdaptCheck = function(force) checks[#checks + 1] = force end
    for _, event in ipairs({ "FQP_TAXI_LANDED", "FQP_HEARTH_ARRIVED", "ZONE_CHANGED_NEW_AREA" }) do
      t.CP.OnGameEvent(event)
    end
    for _, a in ipairs(afters) do
      assert.are.equal(t.ns.K.ADAPT_DEBOUNCE, a.delay)
      a.fn()
    end
    assert.are.same({ true }, checks)
  end)
  it("is not made while a check runs (one at a time)", function()
    local t = A.session(0)
    t.State.co = {}
    t.CP.AdaptCheck(true)
    assert.are.equal(0, #t.improves)
  end)
end)
