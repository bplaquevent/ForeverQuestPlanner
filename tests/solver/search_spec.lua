-- The search of the new solver (specs/004-solver-rewrite: US8, FR-005, FR-024, FR-026; spec 003 FR-045,
-- FR-047, FR-048).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Plan, Search, Simulate = RS.Plan, RS.Search, RS.Simulate
local pt = M.pt

local walk = 1.35 / 7 -- seconds per yard walked straight

local function q(extra)
  local out = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do out[k] = v end
  return out
end

local function step(kind, quest, x, extra)
  local s = { kind = kind, quest = quest, points = { pt(x) } }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local function prepare(quests, steps, extra)
  local f = M.facts({ quests = quests or {}, steps = steps or {} })
  for k, v in pairs(extra or {}) do
    if type(v) == "table" and type(f[k]) == "table" then
      for kk, vv in pairs(v) do f[k][kk] = vv end
    else
      f[k] = v
    end
  end
  return Plan.Prepare(f)
end

local function ctx(extra) return M.ctx(RS, extra) end

-- The route of the placed steps of P in this order of their indices.
local function route(P, ...)
  local r = { P.start }
  for _, ci in ipairs({ ... }) do r[#r + 1] = P.placed[ci] end
  return r
end

-- A search whose best route is r.
local function searching(P, r, c)
  local X = Search.New(P, c or ctx())
  X.core = r
  X.res, X.route = Simulate.Run(P, r, X.ctx)
  X.value = Simulate.Value(X.res)
  return X
end

local function kinds(r)
  local out = {}
  for i = 2, #r do out[#out + 1] = r[i].kind end
  return table.concat(out, " ")
end

-- Two quests: 1 at x = 100 / 200, 2 at x = 1000 / 1100.
local function two()
  return prepare({ [1] = q(), [2] = q() }, { step("take", 1, 100), step("turnin", 1, 200), step("take", 2, 1000),
    step("turnin", 2, 1100) })
end

-- The same two quests with keys, as the game's steps have (the saved order of spec 005 names them).
local function keyed()
  return prepare({ [1] = q(), [2] = q() }, { step("take", 1, 100, { key = "t1" }), step("turnin", 1, 200,
    { key = "u1" }), step("take", 2, 1000, { key = "t2" }), step("turnin", 2, 1100, { key = "u2" }) })
end

-- Flight points A (x = 0, known) and B (x = 6000, unknown), its flight master.
local flights = { nodes = { { id = 1, name = "A", p = pt(0), known = true }, { id = 2, name = "B", p = pt(6000) } },
  edges = { { 1, 2, 6000 }, { 2, 1, 6000 } }, fms = { { node = 2, name = "B", p = pt(6000) } } }

describe("Search.New", function()
  it("starts with no route and the tuning of spec 003", function()
    local X = Search.New({}, "c")
    assert.are.same({ math.huge, 6, 2500, 500, 30, 30, 0.3, "c" }, { X.value, X.opt.MAX_SEGMENT, X.opt.FM_SEARCH,
      X.opt.FM_NEAR, X.opt.LNS_ROUNDS, X.opt.LNS_SHARE, X.opt.LNS_NOISE, X.ctx })
  end)
end)

describe("Search.Point", function()
  it("is the step's first place, else its point", function()
    assert.are.equal(5, Search.Point(step("take", 1, 5)).x)
    assert.are.equal(7, Search.Point({ kind = "hearth", p = pt(7) }).x)
  end)
end)

describe("Search.Complete", function()
  it("needs every placed step", function()
    local P = two()
    assert.is_true(Search.Complete(P, route(P, 1, 2, 3, 4)))
    assert.is_false(Search.Complete(P, route(P, 1, 2, 3)))
  end)
end)

describe("Search.Try", function()
  it("keeps a complete route meeting the rules, shorter by more than 10⁻⁶ s", function()
    local P = two()
    local X = Search.New(P, ctx())
    assert.is_false(Search.Try(X, route(P, 1, 2, 3)))
    assert.is_false(Search.Try(X, route(P, 2, 1, 3, 4)))
    assert.is_true(Search.Try(X, route(P, 3, 4, 1, 2)))
    assert.is_true(Search.Try(X, route(P, 1, 2, 3, 4)))
    assert.near(1100 * walk + 40, X.value, 1e-9)
    assert.is_false(Search.Try(X, route(P, 1, 2, 3, 4)))
  end)
end)

describe("US8 scenario 3: the shorter route wins, whatever its XP", function()
  it("prefers 50 min with 9 000 XP to 52 min with 12 000 XP", function()
    assert.is_true(Simulate.Value({ feasible = true, total = 3000, xpTotal = 9000 })
      < Simulate.Value({ feasible = true, total = 3120, xpTotal = 12000 }))
  end)
end)

describe("Search.QuickTravel", function()
  it("is the travel on the starting network at the starting level", function()
    assert.near(700 * walk, Search.QuickTravel(two(), pt(0), pt(700)), 1e-9)
  end)
end)

describe("Search.Noisy", function()
  it("adds up to the noise share", function()
    local c = ctx()
    assert.are.equal(10, Search.Noisy(10, c))
    for _ = 1, 20 do
      local v = Search.Noisy(10, c, 0.3)
      assert.is_true(v >= 10 and v <= 13)
    end
  end)
end)

describe("Search.Slots", function()
  it("gives the places of a step, cheapest first, none before a glued step", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 1000), step("obj", 1, 1000, { escort = true, glue = true }),
      step("turnin", 1, 2000) })
    local r = route(P, 1, 2)
    local slots = Search.Slots(P, r, P.placed[3], 1, 3, ctx())
    assert.are.same({ 3, 1 }, { slots[1].i, slots[2].i })
    assert.are.equal(2, #slots)
    assert.near(1000 * walk, slots[1].cost, 1e-9)
  end)
end)

describe("Search.CheapestSlot", function()
  it("places a pick-up only where its level is reached (research R4)", function()
    local P = prepare({ [1] = q({ baseXP = 1200 }), [2] = q({ reqLevel = 31 }) },
      { step("take", 1, 100), step("turnin", 1, 200), step("take", 2, 50), step("turnin", 2, 300) },
      { player = { xpMax = 1000 } })
    local X = Search.New(P, ctx())
    local r = route(P, 1, 2)
    assert.are.equal(3, Search.CheapestSlot(X, r, P.placed[3], 1, 3).i)
    assert.is_nil(Search.CheapestSlot(X, r, P.placed[3], 1, 2))
    assert.are.equal(1, Search.CheapestSlot(X, r, P.placed[1], 1, 3).i)
  end)
end)

describe("Search.Construct", function()
  it("inserts every step at its cheapest place, as its rules allow", function()
    local P = two()
    local r, stuck = Search.Construct(Search.New(P, ctx()), { P.start })
    assert.are.same({}, stuck)
    assert.are.same({ 1, 2, 3, 4 }, { r[2].ci, r[3].ci, r[4].ci, r[5].ci })
    assert.is_true(RS.Order.Valid(P, r))
  end)
  it("tells the quests whose steps found no place, and waits a pick-up until its level", function()
    local P = prepare({ [1] = q({ baseXP = 1200 }), [2] = q({ reqLevel = 31 }) },
      { step("take", 2, 50), step("turnin", 2, 300), step("take", 1, 100), step("turnin", 1, 200) },
      { player = { xpMax = 1000 } })
    local r = Search.Construct(Search.New(P, ctx()), { P.start })
    assert.are.same({ 3, 4, 1, 2 }, { r[2].ci, r[3].ci, r[4].ci, r[5].ci })
    P.quests[2].reqLevel = 40
    local _, stuck = Search.Construct(Search.New(P, ctx()), { P.start })
    assert.are.same({ 2 }, stuck)
  end)
end)

describe("Search.Kept", function()
  it("drops the steps of the quests gone and the visits gone", function()
    local v = { kind = "dungeon" }
    assert.is_false(Search.Kept({ quest = 1 }, { [1] = true }, {}))
    assert.is_false(Search.Kept(v, {}, { [v] = true }))
    assert.is_true(Search.Kept({ kind = "fm" }, {}, {}))
  end)
end)

describe("Search.Without", function()
  it("takes out the quests and the steps needing them, a visit alone", function()
    local quests = { [1] = q(), [2] = q({ prereq = { all = { 1 }, any = {} } }), [3] = q() }
    local inside = pt(500)
    inside.instance = 9
    local P = prepare(quests, { step("take", 1, 100), step("turnin", 1, 200), step("take", 2, 300),
      { kind = "obj", quest = 2, points = { inside } }, step("turnin", 2, 400), step("take", 3, 600),
      step("turnin", 3, 700) })
    local fm = { kind = "fm", node = 2, points = { pt(9) } }
    local r = route(P, 1, 2, 3, 4, 5, 6, 7)
    table.insert(r, 3, fm)
    local out = Search.Without(P, r, { [1] = true })
    assert.are.same({ "fm", "take", "turnin" }, { out[2].kind, out[3].kind, out[4].kind })
    assert.are.equal(4, #out)
  end)
end)

describe("Search.MoveRelocate", function()
  it("moves blocks of steps where the route gets shorter", function()
    local P = two()
    local X = searching(P, route(P, 3, 1, 2, 4))
    assert.is_true(Search.MoveRelocate(X))
    assert.near(1100 * walk + 40, X.value, 1e-9)
    assert.is_false(Search.MoveRelocate(X))
  end)
end)

describe("Search.WithoutExtra", function()
  it("takes out a bind or a flight master only", function()
    local core = { {}, { kind = "fm" }, { kind = "take" } }
    assert.are.equal(2, #Search.WithoutExtra(core, 2, core[2]))
    assert.is_nil(Search.WithoutExtra(core, 3, core[3]))
  end)
end)

describe("Search.TryRemovals", function()
  it("tries each step without what is given", function()
    local P = two()
    local r = route(P, 1, 2, 3, 4)
    table.insert(r, 2, { kind = "bind", points = { pt(5000) } })
    local X = searching(P, r)
    local tried = 0
    assert.is_true(Search.TryRemovals(X, function(core, i, st)
      tried = tried + 1
      return Search.WithoutExtra(core, i, st)
    end))
    assert.are.equal(5, #X.core)
    assert.is_true(tried >= 4)
  end)
end)

describe("Search.MoveRemoveExtras", function()
  it("removes a flight master that costs", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 100), step("turnin", 1, 200) }, { world = flights })
    local r = route(P, 1, 2)
    table.insert(r, 2, Search.FlightPathStep(flights.fms[1]))
    local X = searching(P, r)
    assert.is_true(Search.MoveRemoveExtras(X))
    assert.are.equal("take turnin", kinds(X.core))
  end)
end)

describe("Search.UnknownFlightMasters", function()
  it("gives the flight masters neither known nor in the route", function()
    local P = prepare(nil, nil, { world = flights })
    local X = searching(P, { P.start })
    assert.are.equal(1, #Search.UnknownFlightMasters(X))
    X.core = { P.start, Search.FlightPathStep(flights.fms[1]) }
    assert.are.same({}, Search.UnknownFlightMasters(X))
  end)
end)

describe("Search.FlightPathStep", function()
  it("activates the flight master's node at its place", function()
    local st = Search.FlightPathStep(flights.fms[1], true)
    assert.are.same({ "fm", 2, 6000, true, "B" }, { st.kind, st.node, st.points[1].x, st.near, st.title })
  end)
end)

describe("Search.FlightDetours", function()
  it("follows the setting", function()
    assert.is_true(Search.FlightDetours({ k = {} }))
    assert.is_false(Search.FlightDetours({ k = { noFMDetour = true } }))
  end)
end)

describe("Search.InsertAt", function()
  it("puts a step after the i-th", function()
    assert.are.same({ 1, 9, 2 }, Search.InsertAt({ 1, 2 }, 1, 9))
  end)
end)

describe("Search.NearestStep", function()
  it("finds the step nearest a point", function()
    local core = { { p = pt(0) }, { p = pt(500) }, { p = pt(0, 0, 2) } }
    assert.are.same({ 2, 100 }, { Search.NearestStep(core, pt(600)) })
    assert.are.same({}, { Search.NearestStep({ { p = pt(0, 0, 2) } }, pt(600)) })
  end)
end)

-- Two trips to B (x = 6000) from A: the flight master of B makes the way back a flight.
local function trips(extra)
  local f = {}
  for k, v in pairs(flights) do f[k] = v end
  for k, v in pairs(extra or {}) do f[k] = v end
  return prepare({ [1] = q(), [2] = q() }, { step("take", 1, 6000), step("turnin", 1, 0), step("take", 2, 6000),
    step("turnin", 2, 0) }, { world = f })
end

describe("Search.BindStep", function()
  it("binds at the inn's place", function()
    local inn = { name = "inn", p = pt(150) }
    local st = Search.BindStep(inn)
    assert.are.same({ "bind", 150, inn, "inn" }, { st.kind, st.points[1].x, st.inn, st.title })
  end)
end)

describe("Search.ExtraKey", function()
  it("names a flight path by its node and a bind by its inn's point, rounded to the yard", function()
    assert.are.equal("fm:2", Search.ExtraKey("fm", 2))
    assert.are.equal("bind:1:150,-3", Search.ExtraKey("bind", pt(150.2, -3.4)))
    assert.are_not.equal(Search.ExtraKey("bind", pt(150, 0, 0)), Search.ExtraKey("bind", pt(150, 0, 1)))
  end)
end)

describe("Search.MoveFlightMasters", function()
  it("activates an unknown flight master after its nearest step when the route gains", function()
    local P = trips()
    local X = searching(P, route(P, 1, 2, 3, 4))
    assert.is_true(Search.MoveFlightMasters(X))
    assert.are.equal("take fm turnin take turnin", kinds(X.core))
    P.k.noFMDetour = true
    assert.is_false(Search.MoveFlightMasters(searching(P, route(P, 1, 2, 3, 4))))
  end)
end)

describe("Search.MoveBinds", function()
  it("binds at an inn near a step when a hearthstone later gains (spec 003 FR-044)", function()
    local talk = { objective = { kind = "talk", count = 1 } }
    local P = prepare({ [1] = q() }, { step("take", 1, 6000), step("obj", 1, 0, talk), step("turnin", 1, 6000) },
      { world = { recall = { { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0 } }, bind = pt(20000),
        inns = { { name = "inn", p = pt(6000) }, { name = "here", p = pt(20030) } } } })
    local X = searching(P, route(P, 1, 2, 3))
    assert.is_true(Search.MoveBinds(X))
    assert.are.equal("take bind obj turnin", kinds(X.core))
    local Q = prepare({ [1] = q() }, { step("take", 1, 6000), step("turnin", 1, 0) })
    assert.is_false(Search.MoveBinds(searching(Q, route(Q, 1, 2))))
  end)
end)

describe("Search.Local", function()
  it("repeats the moves while one improves the route", function()
    local P = two()
    local X = searching(P, route(P, 3, 1, 4, 2))
    assert.is_true(Search.Local(X) >= 2)
    assert.near(1100 * walk + 40, X.value, 1e-9)
  end)
end)

describe("Search.RouteQuests", function()
  it("gives the quests of the route, a visit's members' too", function()
    local inside = pt(500)
    inside.instance = 9
    local P = prepare({ [1] = q(), [5] = q() }, { step("take", 5, 100),
      { kind = "obj", quest = 1, points = { inside } }, step("turnin", 1, 200), step("turnin", 5, 300) })
    local X = searching(P, route(P, 1, 2, 3, 4))
    local ids, steps = Search.RouteQuests(X)
    assert.are.same({ 1, 5 }, ids)
    assert.are.same({ "dungeon", "turnin" }, { steps[1][1].kind, steps[1][2].kind })
  end)
end)

describe("Search.Rebuild", function()
  it("takes out a zone's quests or some at random and rebuilds; a better route kept", function()
    local P = prepare({ [1] = q(), [2] = q() }, { step("take", 1, 100), step("turnin", 1, 200), step("take", 2, 1000),
      step("turnin", 2, 1100) }, { world = { zoneAt = function(p) return p.x < 500 and 1 or 2 end } })
    local X = searching(P, route(P, 3, 4, 1, 2))
    X.opt.LNS_ROUNDS = 4
    assert.is_true(Search.Rebuild(X) >= 1)
    assert.near(1100 * walk + 40, X.value, 1e-9)
    X = searching(P, { P.start })
    X.core = { P.start }
    assert.are.equal(0, Search.Rebuild(X))
  end)
end)

describe("Search.NearbyFlightMasters", function()
  it("activates a flight master within 500 yd of a step where it costs least", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 5800), step("turnin", 1, 5900) }, { world = flights })
    local X = searching(P, route(P, 1, 2))
    local before = X.value
    Search.NearbyFlightMasters(X)
    assert.are.equal("take turnin fm", kinds(X.core))
    assert.is_true(X.value > before)
    P.k.noFMDetour = true
    X = searching(P, route(P, 1, 2))
    Search.NearbyFlightMasters(X)
    assert.are.equal("take turnin", kinds(X.core))
  end)
end)

describe("FR-024 nearby flight masters, the accepted exception", function()
  it("keeps the flight master even when the route gets longer, none farther than 500 yd", function()
    local P = prepare({ [1] = q() }, { step("take", 1, 5000), step("turnin", 1, 5100) }, { world = flights })
    local X = searching(P, route(P, 1, 2))
    Search.NearbyFlightMasters(X)
    assert.are.equal("take turnin", kinds(X.core))
  end)
end)

describe("Search.Run", function()
  it("constructs, improves and gives the best route", function()
    local X = Search.Run(two(), ctx())
    assert.is_nil(X.stuck)
    assert.near(1100 * walk + 40, X.value, 1e-9)
    assert.are.equal(0, X.rebuilt)
    assert.is_nil(X.kept)
  end)
  it("says the incumbent was kept when no route beats it (spec 005 FR-002)", function()
    local P = keyed()
    P.incumbent = { "t1", "u1", "t2", "u2" }
    local X = Search.Run(P, ctx())
    assert.is_true(X.kept)
    assert.near(1100 * walk + 40, X.value, 1e-9)
    P = keyed()
    P.incumbent = { "t2", "u2", "t1", "u1" }
    X = Search.Run(P, ctx())
    assert.is_false(X.kept)
    assert.near(1100 * walk + 40, X.value, 1e-9)
  end)
  it("gives the quests that found no place, and no route", function()
    local P = two()
    P.quests[2].reqLevel = 40
    local X = Search.Run(P, ctx())
    assert.are.same({ 2 }, X.stuck)
    assert.is_nil(X.route)
  end)
end)

describe("FR-026 every part checks the limit", function()
  it("completes the construction, then stops at the limit, the final pass included", function()
    local P = trips()
    local c = ctx({ maxEvals = 1 })
    local X = Search.Run(P, c)
    assert.is_true(Search.Complete(P, X.core))
    assert.is_nil(kinds(X.core):find("fm"))
    assert.is_true(c.evals <= 3)
  end)
end)

describe("Search.Order", function()
  it("gives the route of the keyed placed steps in that order, start first", function()
    local P = keyed()
    local core = Search.Order(P, { "t2", "u2", "t1", "u1" })
    assert.are.equal(P.start, core[1])
    assert.are.same({ P.placed[3], P.placed[4], P.placed[1], P.placed[2] }, { core[2], core[3], core[4], core[5] })
  end)
  it("takes a dungeon visit by its key", function()
    local inside = pt(150)
    inside.instance = 7
    local P = prepare({ [1] = q() }, { step("take", 1, 100, { key = "t1" }), step("obj", 1, 150, { key = "o1",
      points = { inside } }), step("turnin", 1, 200, { key = "u1" }) })
    local visit = P.placed[2]
    assert.are.equal("dungeon", visit.kind)
    assert.matches("^dungeon:7#", visit.key)
    local core = Search.Order(P, { "t1", visit.key, "u1" })
    assert.are.equal(visit, core[3])
  end)
  it("gives nil for a missing, unknown or repeated key, or another count", function()
    local P = keyed()
    assert.is_nil(Search.Order(P, { "t1", "u1", "t2" }))
    assert.is_nil(Search.Order(P, { "t1", "u1", "t2", "x" }))
    assert.is_nil(Search.Order(P, { "t1", "u1", "t2", "t2" }))
    assert.is_nil(Search.Order(P, { "t1", "u1", "t2", "u2", "t1" }))
  end)
  -- Quest 1 at x = 100 / 200, the flight master B unknown, an inn at x = 150 (spec 005: the saved order holds
  -- the flight paths it activates and the binds it makes).
  local function extras()
    return prepare({ [1] = q() }, { step("take", 1, 100, { key = "t1" }), step("turnin", 1, 200, { key = "u1" }) },
      { world = { nodes = flights.nodes, edges = flights.edges, fms = flights.fms,
        inns = { { name = "inn", p = pt(150) } } } })
  end
  it("takes a flight path to activate and a bind by their keys", function()
    local P = extras()
    local core = Search.Order(P, { "t1", Search.ExtraKey("fm", 2), Search.ExtraKey("bind", pt(150)), "u1" })
    assert.are.equal("take fm bind turnin", kinds(core))
    assert.are.same({ 2, "inn" }, { core[3].node, core[4].inn.name })
  end)
  it("gives nil for a flight path known or absent, an inn absent, or a placed step missing", function()
    local P = extras()
    assert.is_nil(Search.Order(P, { "t1", Search.ExtraKey("fm", 1), "u1" }))
    assert.is_nil(Search.Order(P, { "t1", Search.ExtraKey("fm", 9), "u1" }))
    assert.is_nil(Search.Order(P, { "t1", Search.ExtraKey("bind", pt(999)), "u1" }))
    assert.is_nil(Search.Order(P, { "t1", Search.ExtraKey("fm", 2) }))
  end)
end)

describe("Search.Incumbent", function()
  it("makes the saved order the best route when it beats the search's, and notes its value", function()
    local P = keyed()
    P.incumbent = { "t1", "u1", "t2", "u2" }
    local X = searching(P, route(P, 3, 4, 1, 2))
    local before = X.value
    assert.is_true(Search.Incumbent(X))
    assert.near(1100 * walk + 40, X.value, 1e-9)
    assert.are.equal(X.value, X.incumbentValue)
    assert.is_true(X.value < before)
  end)
  it("notes the value of a saved order worse than the search's and leaves the route", function()
    local P = keyed()
    P.incumbent = { "t2", "u2", "t1", "u1" }
    local X = searching(P, route(P, 1, 2, 3, 4))
    local best = X.value
    assert.is_true(Search.Incumbent(X))
    assert.are.equal(best, X.value)
    assert.is_true(X.incumbentValue > best)
  end)
  it("does nothing without incumbent, with keys that do not match, or an order breaking a rule", function()
    local P = keyed()
    local X = searching(P, route(P, 1, 2, 3, 4))
    assert.is_false(Search.Incumbent(X))
    P.incumbent = { "t1" }
    assert.is_false(Search.Incumbent(X))
    P.incumbent = { "u1", "t1", "t2", "u2" }
    assert.is_false(Search.Incumbent(X))
    assert.is_nil(X.incumbentValue)
  end)
end)
