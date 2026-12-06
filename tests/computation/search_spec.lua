-- Roadbook computation, the search of the fastest route (spec 003: FR-046 to FR-048).
local M = dofile("tests/computation/support.lua")
local RS = M.solver()
local Search = RS.Search

-- Facts of n quests to pick up and turn in, far apart along x.
local function quests(n)
  local qs, steps = {}, {}
  for q = 1, n do
    qs[q] = M.quest()
    steps[#steps + 1] = M.step("take", q, q * 700)
    steps[#steps + 1] = M.step("turnin", q, (n + 1 - q) * 500)
  end
  return { quests = qs, steps = steps }
end

-- The calls of these Search functions while fn runs: their names in order.
local function calls(names, fn, max)
  local got, saved = {}, {}
  for _, name in ipairs(names) do
    saved[name] = Search[name]
    Search[name] = function(...)
      if not max or #got < max then got[#got + 1] = name end
      return saved[name](...)
    end
  end
  local ok, err = pcall(fn)
  for name, f in pairs(saved) do Search[name] = f end
  assert(ok, err)
  return got
end

describe("FR-046 route value [004 FR-005]", function()
  it("is the total time, whatever the XP; a route breaking a rule is worth nothing", function()
    assert.are.equal(3000, RS.Simulate.Value({ feasible = true, total = 3000, xpTotal = 9000 }))
    assert.are.equal(3120, RS.Simulate.Value({ feasible = true, total = 3120, xpTotal = 12000 }))
    assert.are.equal(math.huge, RS.Simulate.Value({ feasible = false, total = 10 }))
  end)
  it("keeps a route only when better by more than 1e-6", function()
    local P = M.problem(RS, { quests = { [1] = M.quest({ inLog = true }) }, steps = { M.step("turnin", 1, 700) } })
    local core = M.route(P, 1)
    local X = M.search(RS, P, core)
    local v = X.value
    X.value = v + 5e-7
    assert.is_false(Search.Try(X, core))
    X.value = v + 2e-6
    assert.is_true(Search.Try(X, core))
  end)
end)

describe("FR-047 search phases", function()
  it("builds, improves locally, destroys and rebuilds, then adds the nearby flight masters", function()
    local got = calls({ "Construct", "Local", "Rebuild", "NearbyFlightMasters" }, function()
      RS.Plan.Run(M.facts(quests(3)), M.ctx(RS, { maxEvals = 5000 }))
    end)
    assert.are.same({ "Construct", "Local", "Rebuild" }, { got[1], got[2], got[3] })
    assert.are.equal("NearbyFlightMasters", got[#got])
    local rebuilds = 0
    for i = 4, #got do
      if got[i] == "Construct" then rebuilds = rebuilds + 1 end
    end
    assert.are.equal(30, rebuilds)
  end)
  it("tries its moves in a fixed order, blocks of 6 steps at most", function()
    local order = calls({ "MoveRelocate", "MoveRemoveExtras", "MoveFlightMasters", "MoveBinds" }, function()
      RS.Plan.Run(M.facts(quests(2)), M.ctx(RS, { maxEvals = 300 }))
    end, 4)
    assert.are.same({ "MoveRelocate", "MoveRemoveExtras", "MoveFlightMasters", "MoveBinds" }, order)
    assert.are.equal(6, Search.New({}, {}).opt.MAX_SEGMENT)
  end)
  it("inserts each step where it costs least, and gives the quest of a step that finds no place", function()
    local P = M.problem(RS, { quests = { [1] = M.quest({ inLog = true }), [2] = M.quest({ inLog = true }) },
      steps = { M.step("turnin", 1, 1000), M.step("turnin", 2, 500) } })
    local route = Search.Construct(Search.New(P, M.ctx(RS)), { P.start })
    assert.are.same({ 2, 1 }, { route[2].quest, route[3].quest })
    local Q = M.problem(RS, { quests = { [1] = M.quest({ inLog = true }) }, steps = { M.step("turnin", 1, 1000) } })
    Q.rules = { pred = { [1] = { 5 } }, anyOf = {}, glue = {}, warnings = {} }
    local r, stuck = Search.Construct(Search.New(Q, M.ctx(RS)), { Q.start })
    assert.are.same({ 1, { 1 } }, { #r, stuck })
  end)
end)

describe("FR-048 limit and determinism [004 FR-026]", function()
  it("gives the same route twice for the same problem and budget", function()
    local outs = {}
    for i = 1, 2 do outs[i] = RS.Plan.Run(M.facts(quests(5)), M.ctx(RS, { maxEvals = 300 })) end
    assert.are.equal(M.kinds(outs[1].route), M.kinds(outs[2].route))
    assert.are.equal(outs[1].total, outs[2].total)
    assert.are.equal(outs[1].stats.evaluations, outs[2].stats.evaluations)
  end)
  it("stops at its evaluations or at its time limit", function()
    local t = 0
    local ctx = RS.Context.New({ clock = function() return t end, pause = function() end, seed = 1, maxTime = 30,
      maxEvals = 40000 })
    ctx.evals = 39999
    assert.is_false(RS.Context.Out(ctx))
    ctx.evals = 40000
    assert.is_true(RS.Context.Out(ctx))
    ctx.evals, t = 0, 31
    assert.is_true(RS.Context.Out(ctx))
    t = 29
    assert.is_false(RS.Context.Out(ctx))
  end)
  it("is given 30 s and 40 000 evaluations in the game, on the game's clock", function()
    local env, ns = M.session()
    local got
    ns.RouteSolver.Plan.Run = function(_, ctx)
      got = ctx
      return {}
    end
    env.debugprofilestop = function() return 5000 end
    ns.Geo.Solve({})
    assert.are.same({ 30, 40000, 5 }, { got.maxTime, got.maxEvals, got.clock() })
  end)
end)
