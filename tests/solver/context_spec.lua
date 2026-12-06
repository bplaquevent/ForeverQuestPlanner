-- The context of a computation: clock, pause and randomness given by the caller (research R3).
local RS = dofile("tests/solver/support.lua").solver()
local Context = RS.Context

local function clockAt(t) return function() return t[1] end end

describe("Context.New", function()
  it("keeps the caller's clock, pause and limits, and starts at no evaluation", function()
    local t = { 5 }
    local ctx = Context.New({ clock = clockAt(t), pause = function() end, seed = 7, maxTime = 30, maxEvals = 10 })
    assert.are.equal(5, ctx.t0)
    assert.are.equal(0, ctx.evals)
    assert.are.equal(30, ctx.maxTime)
    assert.are.equal(10, ctx.maxEvals)
  end)
end)

describe("Context.Out", function()
  it("is reached by evaluations", function()
    local ctx = Context.New({ clock = clockAt({ 0 }), pause = function() end, seed = 1, maxTime = 30, maxEvals = 2 })
    assert.is_false(Context.Out(ctx))
    Context.Count(ctx)
    assert.is_false(Context.Out(ctx))
    Context.Count(ctx)
    assert.is_true(Context.Out(ctx))
  end)
  it("is reached by time", function()
    local t = { 100 }
    local ctx = Context.New({ clock = clockAt(t), pause = function() end, seed = 1, maxTime = 30, maxEvals = 99 })
    t[1] = 129.9
    assert.is_false(Context.Out(ctx))
    t[1] = 130
    assert.is_true(Context.Out(ctx))
  end)
end)

describe("Context.Count", function()
  it("counts an evaluation, then lets the caller pause", function()
    local paused = 0
    local ctx = Context.New({ clock = clockAt({ 0 }), pause = function() paused = paused + 1 end, seed = 1,
      maxTime = 30, maxEvals = 99 })
    Context.Count(ctx)
    Context.Count(ctx)
    assert.are.equal(2, ctx.evals)
    assert.are.equal(2, paused)
  end)
end)

describe("Context.Random", function()
  local function draws(seed, n)
    local ctx = Context.New({ clock = clockAt({ 0 }), pause = function() end, seed = seed, maxTime = 30,
      maxEvals = 99 })
    local out = {}
    for i = 1, n do out[i] = Context.Random(ctx, 1000) end
    return out
  end
  it("gives the same sequence for the same seed, in 1..n", function()
    local a, b = draws(12345, 20), draws(12345, 20)
    assert.are.same(a, b)
    for _, v in ipairs(a) do assert.is_true(v >= 1 and v <= 1000) end
  end)
  it("is Park-Miller: the former solver's first draws from 12345", function()
    -- seed × 16807 mod (2^31 − 1), then seed mod n + 1 (Solver.lua, NewSearch)
    local seed, expected = 12345, {}
    for i = 1, 3 do
      seed = (seed * 16807) % 2147483647
      expected[i] = seed % 1000 + 1
    end
    assert.are.same(expected, draws(12345, 3))
  end)
end)
