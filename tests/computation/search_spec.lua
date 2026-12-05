-- Roadbook computation, the search of the fastest route (spec 003: FR-046 to FR-048).
local M = dofile("tests/computation/support.lua")

-- A list of n quests to pick up and turn in, far apart along x.
local function quests(n)
  local steps = {}
  for q = 1, n do
    steps[#steps + 1] = M.step("take", q * 700, { ti = q, title = "take" .. q })
    steps[#steps + 1] = M.step("turnin", (n + 1 - q) * 500, { ti = q, title = "turnin" .. q })
  end
  local pred = {}
  for q = 1, n do pred[2 * q] = { 2 * q - 1 } end
  return M.list(steps, pred)
end

describe("FR-046 route value", function()
  it("is the total time, whatever the XP", function()
    local S = M.solver()
    local P = M.problem(S)
    local short = S.Objective(P, { time = 3000, xp = 9000, violations = {} }, "custom")
    local long = S.Objective(P, { time = 3120, xp = 12000, violations = {} }, "custom")
    assert.are.equal(3000, short)
    assert.are.equal(3120, long)
    assert.is_true(short < long)
  end)
  it("keeps a route only when better by more than 1e-6", function()
    local S = M.solver()
    local P = M.problem(S, { custom = M.list({ M.step("take", 700) }) })
    local core = { M.start(), P.custom.steps[1] }
    local X = M.search(S, P, core)
    local s = X.score
    X.score = s + 5e-7
    assert.is_false(S.SearchTry(X, core))
    X.score = s + 2e-6
    assert.is_true(S.SearchTry(X, core))
  end)
end)

describe("FR-047 search phases [OQ-014]", function()
  it("builds, improves locally, destroys and rebuilds, then adds the nearby flight masters", function()
    local S = M.solver()
    local calls = {}
    for _, name in ipairs({ "Construct", "LocalSearch", "DestroyAndRebuild", "AddNearbyFlightMasters" }) do
      local f = S[name]
      S[name] = function(...)
        calls[#calls + 1] = name
        return f(...)
      end
    end
    S.Optimize(M.problem(S, { custom = quests(3) }), "custom", { maxEvals = 5000 })
    assert.are.same({ "Construct", "LocalSearch", "DestroyAndRebuild" }, { calls[1], calls[2], calls[3] })
    assert.are.equal("AddNearbyFlightMasters", calls[#calls])
    local rebuilds = 0
    for i = 4, #calls do
      if calls[i] == "Construct" then rebuilds = rebuilds + 1 end
    end
    assert.are.equal(30, rebuilds)
  end)
  it("tries its moves in a fixed order, blocks of 6 steps at most", function()
    local S = M.solver()
    local order = {}
    for _, name in ipairs({ "MoveRelocate", "MoveSpots", "MoveRemoveExtras", "MoveFlightMasters", "MoveBinds" }) do
      local f = S[name]
      S[name] = function(...)
        if #order < 5 then order[#order + 1] = name end
        return f(...)
      end
    end
    S.Optimize(M.problem(S, { custom = quests(2) }), "custom", { maxEvals = 300 })
    assert.are.same({ "MoveRelocate", "MoveSpots", "MoveRemoveExtras", "MoveFlightMasters", "MoveBinds" }, order)
    assert.are.equal(6, S.OPT.MAX_SEGMENT)
  end)
  it("inserts each step where it costs least, and leaves out silently a step whose rule cannot hold", function()
    local S = M.solver()
    local P = M.problem(S, { custom = M.list({ M.step("take", 1000, { title = "far" }),
      M.step("take", 500, { title = "near" }) }) })
    S.Rules(P)
    assert.are.equal("near far", M.titles(S.BuildCustom(P, { M.start() })))
    local Q = M.problem(S, { custom = M.list({ M.step("take", 1000) }, { [1] = { 5 } }) })
    S.Rules(Q)
    assert.are.equal(1, #S.BuildCustom(Q, { M.start() }))
  end)
end)

describe("FR-048 limit and determinism [OQ-007][OQ-015]", function()
  it("gives the same route twice for the same problem and budget", function()
    local outs = {}
    for i = 1, 2 do
      local S = M.solver()
      outs[i] = S.Optimize(M.problem(S, { custom = quests(5) }), "custom", { maxEvals = 300 })
    end
    assert.are.equal(M.titles(outs[1].core), M.titles(outs[2].core))
    assert.are.equal(outs[1].res.time, outs[2].res.time)
    assert.are.equal(outs[1].evals, outs[2].evals)
  end)
  it("stops at 40 000 evaluations or at its time limit", function()
    local S = M.solver()
    assert.are.equal(40000, S.OPT.MAX_EVALS)
    assert.is_true(S.SearchOut({ evals = 40000, maxEvals = S.OPT.MAX_EVALS }))
    assert.is_false(S.SearchOut({ evals = 39999, maxEvals = S.OPT.MAX_EVALS }))
    S.clock = function() return 31 end
    assert.is_true(S.SearchOut({ evals = 0, maxEvals = 1, t0 = 0, maxTime = 30 }))
    S.clock = function() return 29 end
    assert.is_false(S.SearchOut({ evals = 0, maxEvals = 1, t0 = 0, maxTime = 30 }))
    -- the bench sets no maxTime (tools/bench.lua): 60 s of processor time
    assert.are.equal(60, S.OPT.MAX_TIME)
  end)
  it("is given 30 s in the game, on the game's clock", function()
    local env, ns = M.session()
    local got
    ns.Solver.Optimize = function(_, goal, opts)
      got = { goal = goal, maxTime = opts.maxTime }
      return {}
    end
    env.debugprofilestop = function() return 5000 end
    ns.Geo.Solve({})
    assert.are.same({ goal = "custom", maxTime = 30 }, got)
    assert.are.equal(5, ns.Solver.clock())
  end)
end)
