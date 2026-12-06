-- Roadbook computation, teleports, binds and flight masters (spec 003: FR-042 to FR-045).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

local function hearth(extra)
  local s = { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0, name = "Hearthstone" }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local RS = M.solver()

-- Quest i turned in at xs[i] (in the log), a character walking 13.5 yd/s (a walk of d yards takes d / 10 s),
-- with this world: the prepared problem.
local function fast(fields, xs, extra)
  local e = { world = fields, player = { speed = 13.5 }, quests = {}, steps = {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  for n, x in ipairs(xs or {}) do
    e.quests[n] = M.quest({ inLog = true })
    e.steps[n] = M.step("turnin", n, x)
  end
  return M.problem(RS, e)
end

-- The placed steps of P in their order, run with their teleports: the evaluation and the route.
local function run(P)
  local core = { P.start }
  for _, st in ipairs(P.placed) do core[#core + 1] = st end
  return RS.Simulate.Run(P, core, M.ctx(RS))
end

local function count(route, kind) return M.count(route, kind) end

describe("FR-042 teleports [OQ-009]", function()
  it("teleports back when it gains 120 s or more", function()
    local res, route = run(fast({ recall = { hearth() }, bind = pt(3000) }, { 4000 }))
    assert.are.equal("hearth", route[2].kind)
    assert.near(270, route[2].gain, 1e-9)
    assert.near(140, res.total, 1e-9)
  end)
  it("never before a step glued to the previous one", function()
    local P = fast({ recall = { hearth() }, bind = pt(3000) }, { 4000 })
    P.placed[1].glue = true
    local res, route = run(P)
    assert.are.equal(0, count(route, "hearth"))
    assert.near(410, res.total, 1e-9)
  end)
  it("uses one teleport per leg, the one gaining most", function()
    local spell = { key = 3561, p = pt(3900), cast = 30, cd = 0, ready = 0 }
    local _, route = run(fast({ recall = { hearth(), spell }, bind = pt(3000) }, { 4000 }))
    assert.are.equal(1, count(route, "hearth"))
    assert.are.equal(3561, route[2].via)
    assert.near(360, route[2].gain, 1e-9)
  end)
  it("waits for the cooldown between two uses, none before it is ready", function()
    local xs = { 4000, 100, 4000, 100 }
    local _, route = run(fast({ recall = { hearth() }, bind = pt(0) }, xs))
    assert.are.equal(1, count(route, "hearth"))
    _, route = run(fast({ recall = { hearth({ ready = 10000 }) }, bind = pt(0) }, xs))
    assert.are.equal(0, count(route, "hearth"))
  end)
  it("makes a route holding a teleport not ready infeasible, its wait added (004 FR-005)", function()
    local P = fast({ recall = { { key = "hearth", bind = true, ready = 500, cd = 3600, cast = 0 } }, bind = pt(0) },
      { 1000 })
    local res = RS.Simulate.Evaluate(P, { P.start, P.placed[1], { kind = "hearth", via = "hearth", p = pt(0),
      bindDest = true } }, M.ctx(RS))
    assert.are.same({ 390, 1, false, math.huge }, { res.wait[3], #res.recalls, res.feasible,
      RS.Simulate.Value(res) })
    assert.near(500, res.total, 1e-9)
  end)
  it("reads the hearthstone and the class spells known, unless turned off", function()
    local env, ns, log = M.gameData()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    local Geo = ns.Geo
    local runes = 0
    Geo.HearthReady = function() return 0 end
    Geo.SpellKnown = function(spell) return spell == 556 or spell == 3561 end
    Geo.SpellReady = function() return 0 end
    Geo.SpellName = function(spell) return "s" .. spell end
    Geo.ItemCount = function() return runes end
    Geo.areaToUi[1519] = 1519
    env.GetTime = function() return 0 end
    local function keys()
      local out = {}
      for _, s in ipairs(Geo.RecallSources()) do out[#out + 1] = tostring(s.key) .. ":" .. s.cast .. ":" .. s.cd end
      return table.concat(out, ", ")
    end
    assert.are.equal("hearth:30:3600, 556:30:900", keys())
    runes = 2
    assert.are.equal("hearth:30:3600, 556:30:900, 3561:30:0", keys())
    assert.are.equal(2, Geo.RecallSources()[3].charges)
    ns.Settings().noRecallSpells = true
    assert.are.equal(1, #Geo.RecallSources())
    ns.Settings().noHearth = true
    assert.are.equal(0, #Geo.RecallSources())
  end)
end)

describe("FR-043 bind point, arrival", function()
  local function setup()
    local env, ns, log = M.gameData()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    env.GetBindLocation = function() return "area12" end
    ns.Geo.StartBind = function() return nil end
    ns.Geo.ScanServices = function() end
    return ns, ns.Geo
  end
  it("is the bind point saved under the same name", function()
    local ns, Geo = setup()
    ns.LearnedChar().bind = { name = "area12", c = 0, x = 5, y = 6 }
    local p = Geo.CurrentBind()
    assert.are.same({ 5, 6 }, { p.x, p.y })
  end)
  it("else guesses it from the innkeepers of the zone, then the zone's centre", function()
    local _, Geo = setup()
    local inns = { { p = { c = 0, x = 10, y = 20, area = 12 } } }
    Geo.Innkeepers = function() return inns end
    local p = Geo.CurrentBind()
    assert.are.same({ 10, 20 }, { p.x, p.y })
    Geo.bindGuess = nil
    inns[2] = { p = { c = 0, x = 30, y = 40, area = 12 } }
    p = Geo.CurrentBind()
    assert.are.same({ 20, 30, true }, { p.x, p.y, p.approx })
    Geo.bindGuess = nil
    inns = {}
    p = Geo.CurrentBind()
    assert.are.same({ 500, 500, true }, { p.x, p.y, p.approx })
    Geo.bindGuess = nil
    Geo.StartBind = function() return pt(77) end
    assert.are.equal(77, Geo.CurrentBind().x)
  end)
  it("takes a teleport's arrival from the spell's place, then from the one observed", function()
    local _, Geo = setup()
    local e = { spell = 3561, area = 12, x = 38, y = 79 }
    local p = Geo.TeleportDest(e)
    assert.near(380, p.x, 1e-9)
    assert.near(790, p.y, 1e-9)
    assert.is_true(p.approx)
    Geo.TeleportStore()[3561] = pt(1, 2)
    Geo.ForgetTeleportDests()
    assert.are.same({ 1, 2 }, { Geo.TeleportDest(e).x, Geo.TeleportDest(e).y })
  end)
end)

describe("FR-044 binding at an inn", function()
  -- Steps at 300, 9000 and 450 walked at 7 yd/s, in that order: the search on them.
  local function search(fields)
    local e = { world = fields, quests = {}, steps = {} }
    for n, x in ipairs({ 300, 9000, 450 }) do
      e.quests[n] = M.quest({ inLog = true })
      e.steps[n] = M.step("turnin", n, x)
    end
    local P = M.problem(RS, e)
    return M.search(RS, P, M.route(P, 1, 2, 3)), P
  end
  local inn = { name = "Inn", p = pt(400) }
  it("binds at an inn within 500 yd of a step when the route gains", function()
    local X = search({ recall = { hearth() }, inns = { inn } })
    assert.near(17550 * 1.35 / 7 + 30, X.value, 1e-2)
    assert.is_true(RS.Search.MoveBinds(X))
    local xs = {}
    for i = 2, #X.core do xs[#xs + 1] = X.core[i].kind .. "@" .. RS.Search.Point(X.core[i]).x end
    assert.are.equal("bind@400 turnin@300 turnin@9000 turnin@450", table.concat(xs, " "))
    assert.are.equal(20, X.res.onSpot[2])
    local bindAt
    for i, st in ipairs(X.route) do if st.kind == "bind" then bindAt = i end end
    assert.are.equal(inn.p, X.res.bind[bindAt + 1])
    assert.are.equal(1, M.count(X.route, "hearth"))
    assert.is_true(X.value < 17550 * 1.35 / 7 / 1.8)
  end)
  it("does not bind again where the bind point is, without a way back, or far from every step", function()
    assert.is_false(RS.Search.MoveBinds((search({ recall = { hearth() }, inns = { inn }, bind = pt(420) }))))
    assert.is_false(RS.Search.MoveBinds((search({ inns = { inn } }))))
    assert.is_false(RS.Search.MoveBinds((search({ recall = { hearth() }, inns = { { name = "Far", p = pt(-600) } } }))))
  end)
end)

describe("FR-045 flight masters [OQ-007][004 FR-024]", function()
  it("places a flight master at its NPC, else at its flight point", function()
    local _, ns = M.session({ ["OpenMapLink.lua"] = function(n)
      n.OM.FlightNodes = function() return { [1] = { c = 0, x = 1000, y = 0 } } end
    end })
    local Geo = ns.Geo
    Geo.ScanServices = function() end
    Geo.NodeUsable = function() return true end
    Geo.NodePoint = function() return pt(1000) end
    Geo.NodeName = function() return "Node" end
    Geo.MapPoint = function(w) return { c = w.c, x = w.x, y = w.y } end
    Geo.fm = { { id = 77, name = "Gryphon master", p = pt(1100) } }
    local fm = Geo.FlightMasters()[1]
    assert.are.same({ 77, 1100 }, { fm.id, fm.p.x })
    Geo.fmNodes = nil
    Geo.fm = { { id = 77, name = "Gryphon master", p = pt(1150) } }
    fm = Geo.FlightMasters()[1]
    assert.are.same({ "node1", 1000 }, { fm.id, fm.p.x })
  end)
  local function fmWorld(x)
    return { nodes = { { id = 1, p = pt(x) }, { id = 2, p = pt(30000), known = true } },
      edges = { { 1, 2, 30000 - x }, { 2, 1, 30000 - x } }, fms = { { node = 1, p = pt(x), name = "FM" } } }
  end
  -- The search on steps at these x, in that order, in this world.
  local function search(world, xs)
    local e = { world = world, quests = {}, steps = {} }
    local order = {}
    for n, x in ipairs(xs) do
      e.quests[n] = M.quest({ inLog = true })
      e.steps[n] = M.step("turnin", n, x)
      order[n] = n
    end
    local P = M.problem(RS, e)
    return M.search(RS, P, M.route(P, unpack(order)))
  end
  it("activates a flight master within 500 yd of a step, even when the route loses (OQ-007)", function()
    for _, case in ipairs({ { 1300, 1 }, { 1600, 0 } }) do
      local X = search(fmWorld(case[1]), { 1000 })
      local before = X.value
      RS.Search.NearbyFlightMasters(X)
      assert.are.equal(case[2], M.count(X.core, "fm"))
      if case[2] == 1 then
        assert.near(1000 * 1.35 / 7 + 10, before, 1e-2)
        assert.near(1000 * 1.35 / 7 + 10 + 300 * 1.35 / 7 + 10, X.value, 1e-2) -- after the step
      end
    end
  end)
  it("tries a flight master within 2500 yd of a step, kept when the route gains", function()
    local X = search(fmWorld(2400), { 30000, 0, 30000 })
    local before = X.value
    assert.is_true(RS.Search.MoveFlightMasters(X))
    assert.near(90000 * 1.35 / 7 + 30, before, 1e-2)
    assert.is_true(X.value < before / 3)
    assert.is_false((RS.Search.MoveFlightMasters(search(fmWorld(2600), { 30000, 0, 30000 }))))
  end)
  it("makes the activated flight point usable on the next leg", function()
    local w = { nodes = { { id = 1, p = pt(0) }, { id = 2, p = pt(3000), known = true } }, edges = { { 1, 2, 3000 } } }
    local P = M.problem(RS, { world = w, quests = { [1] = M.quest({ inLog = true }) },
      steps = { M.step("turnin", 1, 3000) } })
    local fm = { kind = "fm", node = 1, points = { pt(0) } }
    local res = RS.Simulate.Evaluate(P, { P.start, fm, P.placed[1] }, M.ctx(RS))
    assert.near(130, res.travel[3], 1e-9)
    assert.near(578.571, RS.Simulate.Evaluate(P, { P.start, P.placed[1] }, M.ctx(RS)).travel[2], 1e-3)
  end)
end)
