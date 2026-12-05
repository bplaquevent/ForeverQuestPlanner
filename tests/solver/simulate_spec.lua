-- A route's times, XP, levels and feasibility for the new solver (specs/004-solver-rewrite: US1, US5,
-- FR-004 to FR-006, FR-023).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Plan, Simulate = RS.Plan, RS.Simulate
local pt = M.pt

local walk = 1.35 / 7 -- seconds per yard walked straight

local function q(extra)
  local out = { qLevel = 30, baseXP = 1000, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do out[k] = v end
  return out
end

local function step(kind, quest, x, extra)
  local s = { kind = kind, quest = quest, points = { pt(x) } }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local function hearth(extra)
  local s = { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0 }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

-- The prepared problem of these quests, steps and extra facts.
local function prepare(quests, steps, extra)
  local f = M.facts({ quests = quests, steps = steps })
  for k, v in pairs(extra or {}) do
    if k == "world" or k == "player" then
      for kk, vv in pairs(v) do f[k][kk] = vv end
    else
      f[k] = v
    end
  end
  return Plan.Prepare(f)
end

-- The route of the placed steps in their order, after the start, then these added steps.
local function core(P, ...)
  local r = { P.start }
  for _, st in ipairs(P.placed) do r[#r + 1] = st end
  for _, st in ipairs({ ... }) do r[#r + 1] = st end
  return r
end

local function ctx() return M.ctx(RS) end

describe("Simulate.Sources", function()
  it("gives each teleport its readiness, the charges per pool", function()
    local sources, charges = Simulate.Sources({ world = { recall = { hearth({ ready = 50 }),
      { key = 556, cast = 30, charges = 3, reagent = "rune" } } } })
    assert.are.same({ 50, 0 }, { sources.hearth.ready, sources["556"].ready })
    assert.are.same({ rune = 3 }, charges)
    assert.are.same({}, (Simulate.Sources({})))
  end)
end)

describe("Simulate.Teleport", function()
  local function E(t, charges)
    local sources = Simulate.Sources({ world = { recall = { hearth({ ready = 100 }),
      { key = 556, p = pt(500), cast = 10, cd = 0, charges = 1 } } } })
    return { res = { recalls = {} }, t = t, bind = pt(3000), arrivals = { ["556"] = pt(500) }, sources = sources,
      charges = charges or { ["556"] = 1 } }
  end
  it("casts and arrives at the bind point, or at the spell's arrival", function()
    local e = E(200)
    local wait, cast, dest = Simulate.Teleport(e, 3, { via = "hearth", bindDest = true })
    assert.are.same({ 0, 30, 3000 }, { wait, cast, dest.x })
    wait, cast, dest = Simulate.Teleport(e, 3, { via = 556 })
    assert.are.same({ 0, 10, 500 }, { wait, cast, dest.x })
    assert.are.same({}, e.res.recalls)
    assert.are.equal(0, e.charges["556"])
  end)
  it("waits for one not ready, breaks the route with it, an unknown one or one without charges", function()
    local e = E(40)
    local wait, cast, dest = Simulate.Teleport(e, 3, { via = "hearth", bindDest = true })
    assert.are.same({ 60, 30, 3000 }, { wait, cast, dest.x })
    assert.are.equal(40 + 60 + 30 + 3600, e.sources.hearth.ready)
    e = E(200, { ["556"] = 0 })
    Simulate.Teleport(e, 4, { via = 556 })
    local _, c2, d2 = Simulate.Teleport(e, 5, { via = "x", cast = 7, p = pt(9) })
    assert.are.same({ 4, 5 }, e.res.recalls)
    assert.are.same({ 7, 9 }, { c2, d2.x })
    assert.are.same({ 0, 0 }, { Simulate.Teleport(e, 6, { via = "y" }) })
  end)
end)

describe("Simulate.BelowLevel", function()
  local P = { quests = { [1] = q({ reqLevel = 31 }), [2] = q({ reqLevel = 31, inLog = true }) } }
  it("finds a pick-up below its required level, in a visit too", function()
    assert.is_true(Simulate.BelowLevel(P, step("take", 1, 0), 30))
    assert.is_false(Simulate.BelowLevel(P, step("take", 1, 0), 31))
    assert.is_false(Simulate.BelowLevel(P, step("turnin", 1, 0), 30))
    assert.is_false(Simulate.BelowLevel(P, step("take", 2, 0), 30))
    assert.is_true(Simulate.BelowLevel(P, { kind = "dungeon", members = { step("take", 1, 0) } }, 30))
  end)
end)

describe("Simulate.Gain", function()
  it("gives a visit its members' XP, the kills only with the rested bonus (US5 scenario 2)", function()
    local P = prepare({ [1] = q({ baseXP = 600 }) }, {})
    local monsters = { { level = 30, rank = 0, n = 5 } }
    local kill = step("obj", 1, 0, { objective = { kind = "kill", count = 2, monsters = monsters } })
    local E = { res = { questXP = 0, mobXP = 0 }, state = { level = 30, rested = 1000 } }
    local xp = Simulate.Gain(P, E, { kind = "dungeon", members = { kill, step("turnin", 1, 0) } })
    assert.are.same({ 390 * 2 + 600, 390 * 2, 600, 1000 - 390 }, { xp, E.res.mobXP, E.res.questXP, E.state.rested })
  end)
end)

describe("FR-023 rested XP shown and counted", function()
  it("shows and counts an objective's 600 XP as 1200 with 1000 rested (US5 scenario 1)", function()
    local monsters = { { level = 30, rank = 0, n = 5 } }
    local steps = { step("obj", 1, 0, { objective = { kind = "kill", count = 600 / 195, monsters = monsters } }) }
    local P = prepare({ [1] = q({ inLog = true }) }, steps, { player = { rested = 1000, xpMax = 100000 } })
    local res = Simulate.Evaluate(P, core(P), ctx())
    assert.are.equal(math.floor(600 / 195 * 195) * 2, res.xp[2])
    assert.are.equal(res.xp[2], res.mobXP)
  end)
end)

describe("Simulate.Evaluate", function()
  it("follows the character's state step after step, the levels gained", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 700), step("turnin", 1, 1400) },
      { player = { xp = 0, xpMax = 500 } })
    local c = ctx()
    local res = Simulate.Evaluate(P, core(P), c)
    assert.are.equal(1, c.evals)
    assert.near(700 * walk, res.travel[2], 1e-9)
    assert.are.same({ 10, 10, 0, 0 }, { res.onSpot[2], res.onSpot[3], res.wait[2], res.xp[2] })
    assert.are.same({ 30, 31, 31, 1000, 1000 }, { res.level[2], res.level[3], res.levelAtEnd, res.xp[3], res.xpTotal })
    assert.near(1400 * walk + 20, res.total, 1e-9)
    assert.are.same({ 700, 1400 }, { res.point[2].x, res.leg[3].to.x })
    assert.is_true(res.feasible)
  end)
  it("binds at an inn, flies once a flight master is activated", function()
    local world = { nodes = { { id = 1, name = "A", p = pt(0), known = true }, { id = 2, name = "B", p = pt(6000) } },
      edges = { { 1, 2, 6000 }, { 2, 1, 6000 } }, recall = { hearth() }, bind = pt(9000) }
    local P = prepare({}, {}, { world = world })
    local fm = { kind = "fm", node = 2, points = { pt(6000) } }
    local bind = { kind = "bind", points = { pt(6000) } }
    local back = { kind = "service", points = { pt(0) } }
    local res = Simulate.Evaluate(P, { P.start, fm, bind, back, { kind = "hearth", via = "hearth", bindDest = true } },
      ctx())
    assert.near(6000 / 30 + 30, res.travel[4], 1e-9)
    assert.are.same({ 9000, 6000, 6000 }, { res.bind[2].x, res.bind[4].x, res.point[5].x })
    local again = Simulate.Evaluate(P, { P.start, { kind = "fm", node = 1, points = { pt(0) } } }, ctx())
    assert.are.equal(P.net0, again.net[2])
  end)
  it("leaves out the skipped transport on the first leg only", function()
    local world = { nodes = { { id = 1, p = pt(0), known = true }, { id = 2, p = pt(3000), known = true } },
      edges = { { 1, 2, 3000 }, { 2, 1, 3000 } } }
    local steps = { { kind = "service", points = { pt(3000) } }, { kind = "service", points = { pt(0) } } }
    local P = prepare({}, steps, { world = world, ban = { mode = "flight", from = pt(0) } })
    local res = Simulate.Evaluate(P, core(P), ctx())
    assert.near(3000 * walk, res.travel[2], 1e-9)
    assert.near(130, res.travel[3], 1e-9)
  end)
end)

describe("FR-004 each step's times and the total", function()
  it("gives 200 s for 120 s of travel, 10 s on the spot, a hearthstone ready in 40 s and its cast (US1 2)", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 120 / walk) },
      { world = { recall = { hearth({ ready = 170 }) }, bind = pt(0) } })
    local res = Simulate.Evaluate(P, core(P, { kind = "hearth", via = "hearth", bindDest = true }), ctx())
    assert.near(200, res.total, 1e-9)
    assert.near(120, res.travel[2], 1e-9)
    assert.are.same({ 10, 0, 40, 30, 0 }, { res.onSpot[2], res.onSpot[3], res.wait[3], res.travel[3], res.point[3].x })
    assert.near(130, res.endAt[2], 1e-9)
    assert.are.same({ 30, 30 }, { res.level[2], res.level[3] })
    assert.are.same({ 3 }, res.recalls)
  end)
end)

describe("Simulate.Value", function()
  it("is the total time", function()
    assert.are.equal(5, Simulate.Value({ feasible = true, total = 5 }))
  end)
end)

describe("FR-005 the value is the total time, no penalty", function()
  it("is the total of a feasible route, math.huge otherwise", function()
    assert.are.equal(200, Simulate.Value({ feasible = true, total = 200 }))
    assert.are.equal(math.huge, Simulate.Value({ feasible = false, total = 200 }))
  end)
end)

describe("FR-006 pick-up below its level", function()
  it("makes the route infeasible, the order rules too", function()
    local quests = { [1] = q({ baseXP = 1200 }), [2] = q({ reqLevel = 31 }) }
    local steps = { step("take", 1, 100), step("turnin", 1, 200), step("take", 2, 300), step("turnin", 2, 400) }
    local P = prepare(quests, steps, { player = { xpMax = 1000 } })
    local p = P.placed
    assert.is_true(Simulate.Evaluate(P, { P.start, p[1], p[2], p[3], p[4] }, ctx()).feasible)
    local res = Simulate.Evaluate(P, { P.start, p[3], p[1], p[2], p[4] }, ctx())
    assert.are.same({ 2 }, res.below)
    assert.is_false(res.feasible)
    assert.is_false(Simulate.Evaluate(P, { P.start, p[2], p[1], p[3], p[4] }, ctx()).feasible)
  end)
end)

describe("Simulate.Run", function()
  it("adds the teleports that gain, keeps the route without any", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 4000) }, { world = { recall = { hearth() }, bind = pt(3000) } })
    local res, route = Simulate.Run(P, core(P), ctx())
    assert.are.same({ "hearth", 3 }, { route[2].kind, #route })
    assert.near(30 + 1000 * walk + 10, res.total, 1e-9)
    assert.is_true(res.feasible)
    P = prepare({ [1] = q() }, { step("take", 1, 100) }, { world = { recall = { hearth() }, bind = pt(3000) } })
    local c = core(P)
    assert.are.equal(c, select(2, Simulate.Run(P, c, ctx())))
  end)
  it("removes the teleports found broken once the times moved", function()
    local P = prepare({ [1] = q(), [2] = q() }, { step("take", 1, 4000), step("take", 2, 100), step("take", 1, 4000) },
      { world = { recall = { hearth({ cd = 0, charges = 1 }) }, bind = pt(0) } })
    local base = Simulate.Evaluate(P, core(P), ctx())
    local R = RS.Recall
    local Add = R.Add
    R.Add = function(_, route)
      local out = { route[1] }
      for i = 2, #route do
        out[#out + 1] = { kind = "hearth", via = "hearth", bindDest = true, cast = 30 }
        out[#out + 1] = route[i]
      end
      return out
    end
    local res, route = Simulate.Run(P, core(P), ctx())
    R.Add = Add
    assert.are.equal(5, #route)
    assert.are.same({}, res.recalls)
    assert.is_true(base.total > 0)
  end)
  it("gives up after 4 passes", function()
    local Add, Evaluate = RS.Recall.Add, Simulate.Evaluate
    local calls = 0
    RS.Recall.Add = function(_, route)
      local out = { route[1] }
      for _ = 1, 5 do out[#out + 1] = { kind = "hearth", via = "x" } end
      out[#out + 1] = { kind = "service" }
      return out
    end
    Simulate.Evaluate = function(_, route)
      calls = calls + 1
      return { recalls = #route > 2 and { 2 } or {}, n = #route }
    end
    local res, route = Simulate.Run({}, { { kind = "start" }, { kind = "service" } }, ctx())
    RS.Recall.Add, Simulate.Evaluate = Add, Evaluate
    assert.are.same({ 3, 3, 6 }, { #route, res.n, calls })
  end)
end)
