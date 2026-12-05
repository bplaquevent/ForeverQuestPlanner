-- Roadbook computation, what the route contains (spec 003: FR-005 to FR-010).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

local function kindsOf(stops)
  local out = {}
  for _, s in ipairs(stops) do out[#out + 1] = s.kind end
  return table.concat(out, " ")
end

-- A session building the steps of a quest, places, spots and escorts stubbed.
local function steps()
  local _, ns, log = M.session()
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  ns.Geo.StartPlaces = function() return nil end
  ns.Geo.BestSpot = function() return nil end
  ns.Geo.IsEscort = function() return false end
  ns.Geo.NearestSkillTrainer = function() return nil end
  return ns
end

local function task(kind, remaining, extra)
  local t = { id = 1, kind = kind, xp = 0, remaining = remaining or {},
    targets = { start = { pt(0) }, finish = { pt(5000) } } }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

-- The game's steps of the list, made by CustomPlanSteps from these tasks (CustomTask stubbed).
local function plan(tasks, hooks)
  local _, ns = M.session(M.before("Problem.lua", function(n)
    n.AllPrereqs = function() return {} end
    n.LogById = function() return {} end
  end, hooks))
  local Geo = ns.Geo
  Geo.CustomList = function()
    local out = {}
    for _, t in ipairs(tasks) do out[#out + 1] = { id = t.id, title = t.title } end
    return out
  end
  Geo.ServiceStep = function() return nil end
  Geo.AwaitTags = function() end
  Geo.CustomTask = function(e)
    for _, t in ipairs(tasks) do
      if t.id == e.id then
        if t.fail then error(t.fail) end
        return t.task, t.why
      end
    end
  end
  return Geo.CustomPlanSteps(pt(0), 30)
end

describe("FR-005 the actions left, each once", function()
  it("plans what is left of a quest: pick-up, objectives, profession, turn-in", function()
    local ns = steps()
    local wolf = { kind = "kill", name = "Wolf", points = { pt(100) }, defaultCount = 6 }
    local remaining = ns.RemainingTargets({ objectives = { { text = "Wolf: 3/10", have = 3, need = 10 } } }, { wolf })
    local stops = ns.MakeStops(task("do", remaining), pt(0), 30)
    assert.are.equal("obj turnin", kindsOf(stops))
    assert.are.equal(7, stops[1].r.count)
    assert.are.equal("take obj turnin", kindsOf(ns.MakeStops(task("take", remaining), pt(0), 30)))
    assert.are.equal("take obj skill turnin", kindsOf(ns.MakeStops(task("take", remaining,
      { skillNeed = { skill = 1, need = 50, have = 20 } }), pt(0), 30)))
    assert.are.equal("turnin", kindsOf(ns.MakeStops(task("turnin", remaining), pt(0), 30)))
  end)
end)

describe("FR-006 pick-up places [OQ-022]", function()
  local spawns = { { 10, 10 }, { 24, 10 }, { 40, 10 }, { 55, 10 }, { 70, 10 }, { 85, 10 }, { 100, 10 }, { -1, -1 } }
  local function places(Geo, from)
    local out = {}
    for _, p in ipairs(Geo.StartPlaces(1, from) or {}) do out[#out + 1] = p.x end
    return out
  end
  local function setup()
    local _, ns, log, fake = M.gameData()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    fake.npc[40] = { spawns = { [12] = spawns } }
    fake.quest[1] = { startedBy = { { 40 }, {}, {} } }
    return ns, ns.Geo, fake
  end
  it("checks the 5 places nearest, spawns within 150 yd merged", function()
    local _, Geo = setup()
    assert.are.same({ 1000, 850, 700, 550, 400 }, places(Geo, pt(1000, 100)))
  end)
  it("leaves out a place found empty, all again once every place was", function()
    local ns, Geo = setup()
    Geo.DismissPlace(1, { c = 0, x = 1000, y = 100 })
    assert.are.same({ 850, 700, 550, 400, 100 }, places(Geo, pt(1000, 100)))
    for _, x in ipairs({ 850, 700, 550, 400, 100 }) do Geo.DismissPlace(1, { c = 0, x = x, y = 100 }) end
    assert.are.equal(5, #places(Geo, pt(1000, 100)))
    assert.is_nil(ns.Settings().dismissedPlaces[1])
  end)
  it("has a single place for one spawn place or several givers", function()
    local _, Geo, fake = setup()
    fake.npc[41] = { spawns = { [12] = { { 10, 10 } } } }
    fake.quest[2] = { startedBy = { { 41 }, {}, {} } }
    fake.quest[3] = { startedBy = { { 40, 41 }, {}, {} } }
    assert.is_nil(Geo.StartPlaces(2, pt(0)))
    assert.is_nil(Geo.StartPlaces(3, pt(0)))
  end)
  it("makes one pick-up step per place, before the objectives", function()
    local ns, Geo = setup()
    Geo.BestSpot = function() return nil end
    Geo.IsEscort = function() return false end
    local stops = ns.MakeStops(task("take", { { tg = { kind = "kill", points = { pt(3000) } }, count = 1 } }),
      pt(1000, 100), 30)
    assert.are.equal(7, #stops)
    assert.are.equal(5, stops[1].search.n)
    assert.are.equal("obj", stops[6].kind)
    assert.are.equal("turnin", stops[7].kind)
  end)
end)

describe("FR-007 givers located, item pick-up, turn-in nearest [OQ-011]", function()
  it("starts at the givers, or where the item starting it drops", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[40] = { spawns = { [12] = { { 10, 0 } } } }
    fake.object[50] = { spawns = { [12] = { { 20, 0 } } } }
    fake.npc[42] = { spawns = { [12] = { { 30, 0 } } } }
    fake.item[7] = { npcDrops = { 42 } }
    fake.item[8] = {}
    local function xs(id, by)
      fake.quest[id] = { startedBy = by }
      local out = {}
      for _, p in ipairs(ns.StartPoints(id)) do out[#out + 1] = p.x end
      return out
    end
    assert.are.same({ 100, 200 }, xs(1, { { 40 }, { 50 }, {} }))
    assert.are.same({ 300 }, xs(2, { { 40 }, {}, { 7 } }))
    assert.are.same({ 100 }, xs(3, { { 40 }, {}, { 8 } }))
    assert.are.same({}, xs(4, { {}, {}, { 7 } }))
  end)
  it("turns in at the turn-in point nearest the last step", function()
    local ns = steps()
    local stops = ns.MakeStops(task("do", { { tg = { kind = "kill", points = { pt(4900) } }, count = 1 } },
      { targets = { start = { pt(0) }, finish = { pt(0), pt(5000) } } }), pt(0), 30)
    assert.are.equal(5000, stops[#stops].p.x)
  end)
end)

describe("FR-008 reasons and warnings", function()
  local function setup()
    local _, ns, log = M.gameData()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    local Geo = ns.Geo
    Geo.StartPlaces = function() return nil end
    Geo.BestSpot = function() return nil end
    Geo.IsEscort = function() return false end
    Geo.SkillNeed = function() return nil end
    return ns, Geo
  end
  local function located(Geo, id, extra)
    local t = { start = { pt(0) }, finish = { pt(100) }, missing = 0 }
    for k, v in pairs(extra or {}) do t[k] = v end
    Geo.targets[id] = t
    return t
  end
  it("tells why a quest cannot be planned", function()
    local ns, Geo = setup()
    local L = ns.L
    located(Geo, 1, { finish = {} })
    located(Geo, 2)
    located(Geo, 3)
    located(Geo, 4, { start = {} })
    located(Geo, 5)
    local function why(id, logById)
      local _, reason = Geo.CustomTask({ id = id, title = "q" }, pt(0), 30, logById or {})
      return reason
    end
    assert.are.equal(L["turn-in NPC not located"], why(1))
    assert.are.equal(L["failed: abandon it and pick it up again"], why(2, { [2] = { failed = true } }))
    assert.are.equal(L["an objective is not located"],
      why(3, { [3] = { objectives = { { text = "Thing: 0/5", have = 0, need = 5 } } } }))
    assert.are.equal(L["quest giver not located"], why(4))
    Geo.SkillNeed = function() return { need = 50, have = 20, name = "Minage" } end
    assert.are.equal(string.format(L["%s %d required to turn in (you: %d)"], "Minage", 50, 20),
      why(5, { [5] = { complete = true } }))
  end)
  it("warns on an objective not located", function()
    local ns, Geo = setup()
    local L = ns.L
    local t = located(Geo, 1)
    t[1] = { kind = "kill", name = "Wolf", points = { pt(50) }, defaultCount = 6 }
    local task1 = Geo.CustomTask({ id = 1, title = "q" }, pt(0), 30, { [1] = { objectives = {
      { text = "Wolf: 0/5", have = 0, need = 5 }, { text = "Thing: 0/5", have = 0, need = 5 } } } })
    assert.are.equal(L["an objective is not located"], task1.warn)
    located(Geo, 2, { missing = 1 })
    assert.are.equal(L["an objective is not located"], Geo.CustomTask({ id = 2, title = "q" }, pt(0), 30, {}).warn)
  end)
  it("reports an internal error as the reason", function()
    local cp, _, unplanned = plan({ { id = 1, title = "Q", fail = "boom" } })
    assert.is_nil(cp)
    assert.truthy(tostring(unplanned[1].reason):find("boom", 1, true))
  end)
end)

describe("FR-009 one visit per dungeon, waves", function()
  local function quest(id, insideX)
    local A = { id = id, pres = {}, stops = {
      { kind = "take", p = pt(0) },
      { kind = "obj", p = { c = 0, x = insideX, y = 0, instance = "G" } },
      { kind = "turnin", p = pt(200) } } }
    for _, s in ipairs(A.stops) do s.task = A end
    return A
  end
  it("does every step of a dungeon in one visit", function()
    local _, ns = M.session()
    local A, B = quest(1, 100), quest(2, 150)
    local visits = ns.Geo.GroupDungeons({ A, B })
    assert.are.equal(1, #visits)
    local D = visits[1]
    assert.are.equal(A.stops[2].p, D.p)
    assert.are.equal(3600, D.work)
    assert.are.equal(3, #A.order)
    assert.are.equal(A.stops[1], A.order[1])
    assert.are.equal(D, A.order[2])
    assert.are.equal(A.stops[3], A.order[3])
  end)
  it("visits again for a quest that needs another turned in outside first", function()
    local _, ns = M.session()
    local A, B = quest(1, 100), quest(2, 150)
    B.pres = { A }
    assert.are.equal(2, #ns.Geo.GroupDungeons({ A, B }))
  end)
end)

describe("FR-010 service shortcut [OQ-009]", function()
  it("makes a 60 s step of the service asked", function()
    local _, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    ns.Settings().service = { kind = "vendor", name = "V", p = pt(10) }
    ns.Geo.ServicePending = function() return ns.Settings().service end
    local s = ns.Geo.ServiceStep()
    assert.are.same({ "service", 60 }, { s.kind, s.work })
  end)
  it("comes first through the rules of the list", function()
    local S = M.solver()
    local function run(pred)
      local list = { M.step("service", 1000, { work = 60 }), M.step("take", 5) }
      local P = M.problem(S, { custom = M.list(list, pred, 1) })
      return S.Optimize(P, "custom", { maxEvals = 200 })
    end
    local out = run({ [2] = { 1 } })
    assert.are.equal("service take", M.titles(out.route))
    -- the service is first through the rules the game adds (Geo.CustomPlanSteps), not by itself
    assert.are.equal("take service", M.titles(run({}).route))
    local only = S.Optimize(M.problem(S, { custom = M.list({ M.step("service", 1000, { work = 60 }) }, {}, 1) }),
      "custom", { maxEvals = 200 })
    assert.near(1000 * 1.35 / 7 + 60, only.res.time, 1e-3)
  end)
  it("may come after a teleport (OQ-009)", function()
    local S = M.solver()
    local list = { M.step("service", 6000, { work = 60 }), M.step("take", 6100) }
    local P = M.problem(S, { world = { recall = { { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0 } },
      bind = pt(5900) }, custom = M.list(list, { [2] = { 1 } }, 1) })
    local out = S.Optimize(P, "custom", { maxEvals = 200 })
    assert.are.equal("hearth service take", M.titles(out.route))
    assert.near(128.571, out.res.time, 1e-3)
  end)
  it("goes to the service NPC reached soonest", function()
    local env, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    env.GetTime = function() return 0 end
    env.UnitLevel = function() return 30 end
    local Geo = ns.Geo
    local npcs
    Geo.ServiceNpcs = function() return { vendor = npcs } end
    local function vendors(from, to, extra)
      local out = {}
      for i = from, to do out[#out + 1] = { id = i - from + 1, name = "v", p = pt(1000 + (i - from + 1) * 100) } end
      for _, e in ipairs(extra or {}) do out[#out + 1] = e end
      return out
    end
    M.useWorld(ns, { docks = { { name = "a", p = pt(10) }, { name = "b", p = pt(20000) } },
      links = { { 1, 2, "boat" } } })
    npcs = vendors(1, 12, { { id = 13, name = "v", p = pt(20010) } })
    local best = Geo.NearestService("vendor", pt(0))
    assert.are.equal(1, best.id)
    assert.near(1100 * 1.35 / 7, best.time, 1e-2)
    Geo.svcNear = nil
    npcs = vendors(1, 11, { { id = 13, name = "v", p = pt(20010) } })
    best = Geo.NearestService("vendor", pt(0))
    assert.are.equal(13, best.id)
    assert.near(183.857, best.time, 1e-3)
    Geo.svcNear = nil
    M.useWorld(ns, { docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(900, 0, 1) } },
      links = { { 1, 2, "boat" } } })
    Geo.FlightMasters = function() return { { p = pt(0, 0, 1) } } end
    npcs = {}
    for i = 1, 9 do npcs[i] = { id = 100 + i, name = "v", p = pt(i * 100, 0, 1) } end
    best = Geo.NearestService("vendor", pt(0))
    assert.are.equal(108, best.id)
    assert.near(180 + 100 * 1.35 / 7, best.time, 1e-2)
  end)
end)
