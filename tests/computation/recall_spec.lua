-- Roadbook computation, teleports, binds and flight masters (spec 003: FR-042 to FR-045).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

local function hearth(extra)
  local s = { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0, name = "Hearthstone" }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

-- A character walking 13.5 yd/s (a walk of d yards takes d / 10 s), with this world.
local function fast(S, fields, extra)
  local e = { world = fields, player = { speed = 13.5 } }
  for k, v in pairs(extra or {}) do e[k] = v end
  return M.problem(S, e)
end

local function count(route, kind) return M.count(route, kind) end

describe("FR-042 teleports [OQ-009]", function()
  it("teleports back when it gains 120 s or more", function()
    local S = M.solver()
    local P = fast(S, { recall = { hearth() }, bind = pt(3000) })
    local res, route = S.Simulate(P, { M.start(), M.step("take", 4000) }, "custom")
    assert.are.equal("hearth", route[2].kind)
    assert.near(270, route[2].gain, 1e-9)
    assert.near(130, res.time, 1e-9)
  end)
  it("never before a step glued to the previous one", function()
    local S = M.solver()
    local P = fast(S, { recall = { hearth() }, bind = pt(3000) })
    local res, route = S.Simulate(P, { M.start(), M.step("take", 4000, { glue = true }) }, "custom")
    assert.are.equal(0, count(route, "hearth"))
    assert.near(400, res.time, 1e-9)
  end)
  it("uses one teleport per leg, the one gaining most", function()
    local S = M.solver()
    local spell = { key = 3561, p = pt(3900), cast = 30, cd = 0, ready = 0 }
    local P = fast(S, { recall = { hearth(), spell }, bind = pt(3000) })
    local _, route = S.Simulate(P, { M.start(), M.step("take", 4000) }, "custom")
    assert.are.equal(1, count(route, "hearth"))
    assert.are.equal(3561, route[2].via)
    assert.near(360, route[2].gain, 1e-9)
  end)
  it("waits for the cooldown between two uses, none before it is ready", function()
    local S = M.solver()
    local core = { M.start(), M.step("take", 4000), M.step("take", 100), M.step("take", 4000), M.step("take", 100) }
    local P = fast(S, { recall = { hearth() }, bind = pt(0) })
    local _, route = S.Simulate(P, core, "custom")
    assert.are.equal(1, count(route, "hearth"))
    local Q = fast(S, { recall = { hearth({ ready = 10000 }) }, bind = pt(0) })
    _, route = S.Simulate(Q, core, "custom")
    assert.are.equal(0, count(route, "hearth"))
  end)
  it("makes a route holding a teleport not ready worse than any other, its wait added", function()
    local S = M.solver()
    assert.are.equal(1e12 + 1, S.Objective({}, { time = 5, violations = { { kind = "recall" } } }, "custom"))
    local res = S.Evaluate(fast(S, { recall = { { key = "hearth", ready = 500, cd = 3600 } }, bind = pt(0) }),
      { M.start(), M.step("take", 1000), { kind = "hearth", via = "hearth", p = pt(0) } })
    assert.are.equal(400, res.wait)
    assert.are.equal(1, #res.violations)
    assert.are.equal("recall", res.violations[1].kind)
    assert.near(530, res.time, 1e-9)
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
  local function steps() return { M.step("take", 300), M.step("take", 9000), M.step("take", 450) } end
  local function search(S, fields)
    local P = M.problem(S, { world = fields })
    P.custom = M.list(steps())
    local core = { M.start() }
    for _, s in ipairs(P.custom.steps) do core[#core + 1] = s end
    return M.search(S, P, core), P
  end
  local inn = { name = "Inn", p = pt(400) }
  it("binds at an inn within 500 yd of a step when the route gains", function()
    local S = M.solver()
    local X = search(S, { recall = { hearth() }, inns = { inn } })
    assert.near(3384.64, X.score, 1e-2)
    assert.is_true(S.MoveBinds(X))
    local xs = {}
    for i = 2, #X.core do xs[#xs + 1] = X.core[i].kind .. "@" .. X.core[i].p.x end
    assert.are.equal("bind@400 take@300 take@9000 take@450", table.concat(xs, " "))
    assert.near(1833.93, X.score, 1e-2)
    assert.are.equal(20, X.core[2].work)
    local bindAt
    for i, st in ipairs(X.route) do if st.kind == "bind" then bindAt = i end end
    assert.are.equal(inn.p, X.res.binds[bindAt + 1])
    assert.are.equal(1, M.count(X.route, "hearth"))
  end)
  it("does not bind again where the bind point is, without a way back, or far from every step", function()
    local S = M.solver()
    assert.is_false(S.MoveBinds((search(S, { recall = { hearth() }, inns = { inn }, bind = pt(420) }))))
    assert.is_false(S.MoveBinds((search(S, { inns = { inn } }))))
    assert.is_false(S.MoveBinds((search(S, { recall = { hearth() }, inns = { { name = "Far", p = pt(-600) } } }))))
  end)
end)

describe("FR-045 flight masters [OQ-007]", function()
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
  it("activates a flight master within 500 yd of a step, even when the route loses (OQ-007)", function()
    local S = M.solver()
    for _, case in ipairs({ { 1300, 1 }, { 1600, 0 } }) do
      local P = M.problem(S, { world = fmWorld(case[1]) })
      P.custom = M.list({ M.step("take", 1000) })
      local X = M.search(S, P, { M.start(), P.custom.steps[1] })
      local before = X.score
      S.AddNearbyFlightMasters(X)
      assert.are.equal(case[2], M.count(X.core, "fm"))
      if case[2] == 1 then
        assert.near(192.86, before, 1e-2)
        assert.near(260.71, X.score, 1e-2)
      end
    end
  end)
  it("tries a flight master within 2500 yd of a step, kept when the route gains", function()
    local S = M.solver()
    local function try(x)
      local P = M.problem(S, { world = fmWorld(x) })
      P.custom = M.list({ M.step("take", 30000), M.step("take", 0), M.step("take", 30000) })
      local core = { M.start() }
      for _, s in ipairs(P.custom.steps) do core[#core + 1] = s end
      local X = M.search(S, P, core)
      local before = X.score
      return S.MoveFlightMasters(X), X, before
    end
    local kept, X, before = try(2400)
    assert.is_true(kept)
    assert.near(17357.14, before, 1e-2)
    assert.near(4248.57, X.score, 1e-2)
    assert.is_false((try(2600)))
  end)
  it("makes the activated flight point usable on the next leg", function()
    local S = M.solver()
    local w = { nodes = { { id = 1, p = pt(0) }, { id = 2, p = pt(3000), known = true } }, edges = { { 1, 2, 3000 } } }
    local P = M.problem(S, { world = w })
    local res = S.Evaluate(P, { M.start(), M.step("fm", 0, { fmNode = 1 }), M.step("take", 3000) })
    assert.near(130, res.travel[3], 1e-9)
    local Q = M.problem(S, { world = w })
    assert.near(578.571, S.Evaluate(Q, { M.start(), M.step("take", 3000) }).travel[2], 1e-3)
  end)
end)
