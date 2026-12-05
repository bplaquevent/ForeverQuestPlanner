-- Roadbook computation, the order rules of the quests (spec 003: FR-035 to FR-041).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

-- A quest's game steps: {kind, x[, objective kind | place]} each; pick-up places carry search.
local function quest(id, kind, ...)
  local task = { id = id, title = "q" .. id, kind = kind, pres = {}, stops = {} }
  for _, d in ipairs({ ... }) do
    local s = { kind = d[1], task = task, p = d.p or pt(d[2]), work = 1, search = d.search }
    if d[1] == "obj" then s.r = { count = 1, tg = { kind = d[3], name = "t" .. #task.stops } } end
    task.stops[#task.stops + 1] = s
  end
  return task
end

-- Order rules of these tasks, as a computation makes them.
local function rules(Geo, tasks)
  Geo.GroupDungeons(tasks)
  return (Geo.CustomConstraints(tasks))
end

local function has(list, x)
  for _, v in ipairs(list or {}) do if v == x then return true end end
  return false
end

describe("FR-035 pick-up first, turn-in last [OQ-013]", function()
  it("puts every step after the pick-up and the turn-in after all", function()
    local _, ns = M.session()
    local T = quest(1, "take", { "take", 0 }, { "obj", 10, "kill" }, { "obj", 20, "buy" }, { "obj", 30, "kill" },
      { "turnin", 40 })
    local pred = rules(ns.Geo, { T })
    local s = T.stops
    assert.is_nil(pred[s[1]])
    for i = 2, 5 do assert.is_true(has(pred[s[i]], s[1])) end
    for i = 2, 4 do assert.is_true(has(pred[s[5]], s[i])) end
  end)
  it("puts the objectives after every pick-up place, no rule between the places", function()
    local _, ns = M.session()
    local T = quest(1, "take", { "take", 0, search = { i = 1, n = 2 } }, { "take", 300, search = { i = 2, n = 2 } },
      { "obj", 10, "kill" }, { "turnin", 40 })
    local pred = rules(ns.Geo, { T })
    local s = T.stops
    assert.is_true(has(pred[s[3]], s[1]) and has(pred[s[3]], s[2]))
    assert.is_false(has(pred[s[2]], s[1]))
    assert.is_false(has(pred[s[1]], s[2]))
  end)
  it("sets no rule on a visit holding both the pick-up and the turn-in (OQ-013)", function()
    local _, ns = M.session()
    local inside = { c = 0, x = 50, y = 0, instance = "H" }
    local T = quest(1, "take", { "take", p = inside }, { "obj", 500, "kill" }, { "turnin", p = inside })
    local pred = rules(ns.Geo, { T })
    local D, obj = T.order[1], T.stops[2]
    assert.are.equal("dungeon", D.kind)
    assert.are.equal(1, #pred[obj])
    assert.are.equal(D, pred[obj][1])
    assert.is_nil(pred[D])
  end)
end)

describe("FR-036 free and fixed objectives [OQ-002][OQ-003]", function()
  it("keeps a fixed objective at its place among the others, in the planned order (OQ-002)", function()
    local _, ns = M.session()
    local T = quest(1, "do", { "obj", 10, "kill" }, { "obj", 20, "buy" }, { "obj", 30, "kill" }, { "turnin", 40 })
    local pred = rules(ns.Geo, { T })
    local s = T.stops
    assert.is_true(has(pred[s[2]], s[1]))
    assert.is_true(has(pred[s[3]], s[2]))
    assert.is_false(has(pred[s[1]], s[3]))
  end)
  it("frees the monsters, the items and the objects only; a purchase is fixed (OQ-003)", function()
    local S = M.solver()
    local function free(kind, extra)
      local st = { kind = "obj", obj = { kind = kind } }
      for k, v in pairs(extra or {}) do st[k] = v end
      return S.FreeObjective(st)
    end
    assert.are.same({ true, true, true }, { free("kill"), free("item"), free("object") })
    assert.are.same({ false, false, false, false, false }, { free("buy"), free("kill", { escort = true }),
      S.FreeObjective({ kind = "obj", obj = { kind = "kill", fixed = true } }), free("talk"), free("explore") })
  end)
end)

describe("FR-037 escort bound to its pick-up [OQ-021]", function()
  it("glues the escort to the step before it", function()
    local _, ns = M.session()
    local T = quest(3, "take", { "take", 0 }, { "obj", 1000, "explore" }, { "turnin", 40 })
    T.stops[2].glue, T.stops[2].escort = true, true
    local pred = rules(ns.Geo, { T })
    local P = { quests = { [3] = {} } }
    ns.Problem.Custom(P, { tasks = { T }, steps = T.order, pred = pred })
    assert.are.equal(1, P.custom.steps[2].glueTo)
  end)
  it("allows no step between them", function()
    local S = M.solver()
    local P = M.problem(S, { custom = M.list({ M.step("take", 0), M.step("obj", 100, { glueTo = 1 }),
      M.step("take", 50) }) })
    local s = P.custom.steps
    assert.is_false(S.ValidCustom(P, { M.start(), s[1], s[3], s[2] }))
    assert.is_true(S.ValidCustom(P, { M.start(), s[1], s[2], s[3] }))
  end)
  it("is not glued to a pick-up inside a dungeon", function()
    local _, ns = M.session()
    local T = quest(3, "take", { "take", p = { c = 0, x = 0, y = 0, instance = "G" } }, { "obj", 1000, "explore" },
      { "turnin", 40 })
    T.stops[2].glue = true
    ns.Geo.GroupDungeons({ T })
    assert.is_nil(T.stops[2].glue)
  end)
end)

describe("FR-038 prerequisites before every pick-up [OQ-012]", function()
  local function plan(kind3)
    local _, ns = M.session(M.before("Problem.lua", function(n)
      n.AllPrereqs = function(id) return id == 3 and { 1, 2 } or {} end
      n.LogById = function() return {} end
    end))
    local Geo = ns.Geo
    local tasks = { quest(1, "turnin", { "turnin", 100 }), quest(2, "turnin", { "turnin", 200 }),
      quest(3, kind3, { kind3 == "take" and "take" or "obj", 300, "kill" }, { "turnin", 400 }) }
    Geo.CustomList = function() return { { id = 1 }, { id = 2 }, { id = 3 } } end
    Geo.ServiceStep = function() return nil end
    Geo.AwaitTags = function() end
    Geo.CustomTask = function(e) return tasks[e.id] end
    return Geo.CustomPlanSteps(pt(0), 30), tasks
  end
  it("turns in every prerequisite of the list before the pick-up of its follow-up", function()
    local cp, tasks = plan("take")
    local pre = cp.pred[tasks[3].stops[1]]
    assert.is_true(has(pre, tasks[1].stops[1]) and has(pre, tasks[2].stops[1]))
    assert.are.equal(2, #tasks[3].pres)
  end)
  it("sets no rule for a follow-up already picked up", function()
    local cp, tasks = plan("do")
    assert.is_false(has(cp.pred[tasks[3].stops[1]], tasks[1].stops[1]))
  end)
end)

describe("FR-039 cycle: rule dropped, warning", function()
  it("drops the rule closing a cycle and marks its step", function()
    local S = M.solver()
    local P = M.problem(S, { custom = M.list({ M.step("take", 5000), M.step("take", 6000), M.step("take", 10) },
      { [1] = { 2 }, [2] = { 1 }, [3] = { 1 } }) })
    local r = S.Rules(P)
    assert.are.same({ 2 }, r[1])
    assert.is_nil(r[2])
    assert.are.same({ 1 }, r[3])
    assert.is_true(P.custom.steps[2].relaxed)
  end)
  it("warns on the quest", function()
    local _, ns = M.session()
    ns.Geo.FromSolver = function() return {}, {} end
    local t = {}
    ns.Geo.ListRoute({ custom = { steps = { { relaxed = true, src = { task = t } } } } },
      { res = { violations = {} }, route = {} })
    assert.is_true(t.orderWarn)
  end)
end)

describe("FR-040 pick-up below its level [KD-002][OQ-008]", function()
  local function penalty(core)
    local S = M.solver()
    local P = M.problem(S)
    local res = S.Evaluate(P, core)
    return S.Objective(P, res, "custom") - res.time, res
  end
  it("costs 3600 s for each pick-up below the required level, per place (OQ-008)", function()
    local extra, res = penalty({ M.start(), M.step("take", 100, { reqLevel = 32, ci = 1 }) })
    assert.are.equal(1, #res.violations)
    assert.are.equal("level", res.violations[1].kind)
    assert.near(3600, extra, 1e-6)
    extra = penalty({ M.start(), M.step("take", 100, { reqLevel = 32, ci = 1 }),
      M.step("take", 200, { reqLevel = 32, ci = 2 }) })
    assert.near(7200, extra, 1e-6)
  end)
  it("does not check a pick-up inside a dungeon visit (KD-002)", function()
    local _, res = penalty({ M.start(), M.step("dungeon", 100, { members = {
      M.step("take", 100, { reqLevel = 40 }) } }) })
    assert.are.equal(0, #res.violations)
  end)
  it("reads the required level and warns on the quest", function()
    local _, ns, _, fake = M.gameData()
    local Geo = ns.Geo
    Geo.StartPlaces = function() return nil end
    Geo.IsEscort = function() return false end
    Geo.SkillNeed = function() return nil end
    for id, req in pairs({ [1] = 32, [2] = 28 }) do
      fake.quest[id] = { requiredLevel = req }
      Geo.targets[id] = { start = { pt(0) }, finish = { pt(100) }, missing = 0 }
    end
    assert.are.equal(32, Geo.CustomTask({ id = 1, title = "a" }, pt(0), 30, {}).reqLevel)
    assert.is_nil(Geo.CustomTask({ id = 2, title = "b" }, pt(0), 30, {}).reqLevel)
    Geo.FromSolver = function() return {}, {} end
    local t = {}
    Geo.ListRoute({}, { res = { violations = { { kind = "level", i = 2 } } }, route = { {}, { src = { task = t } } } })
    assert.is_true(t.levelWarn)
  end)
end)

describe("FR-041 steps on the spot first", function()
  local function follow()
    local t = M.follow()
    local Geo, CP = t.Geo, t.CP
    Geo.Tracking = function() return true end
    Geo.ServicePending = function() return nil end
    CP.StepDone = function() return false end
    CP.Busy = function() return false end
    t.replans = {}
    CP.Replan = function(_, opts)
      t.replans[#t.replans + 1] = opts.near
      return true
    end
    return t
  end
  local function check(second, extra)
    local t = follow()
    if extra then extra(t) end
    M.freeze(t.Geo, M.gameStep("turnin", 1, 5000), second)
    t.CP.NearbyCheck()
    return t.replans[1]
  end
  it("brings a step within 150 yd before the others", function()
    local near = check(M.gameStep("take", 2, 100))
    assert.is_true(near.keys["take:2:nil"])
    assert.is_nil(check(M.gameStep("take", 2, 200)))
  end)
  it("does nothing when the step comes first already, while busy, with a service, or below its level", function()
    local t = follow()
    M.freeze(t.Geo, M.gameStep("take", 2, 100), M.gameStep("turnin", 1, 5000))
    t.CP.NearbyCheck()
    assert.are.equal(0, #t.replans)
    assert.is_nil(check(M.gameStep("take", 2, 100), function(x) x.CP.Busy = function() return true end end))
    assert.is_nil(check(M.gameStep("take", 2, 100), function(x)
      x.Geo.ServicePending = function() return { kind = "vendor" } end
    end))
    assert.is_nil(check(M.gameStep("take", 2, 100), function(x) x.data[2] = { requiredLevel = 31 } end))
  end)
  it("takes an objective up to the character's level + 2, an elite one up to − 2", function()
    local function obj(level) return M.gameStep("obj", 2, 100, { task = { id = 2, title = "q2", level = level } }) end
    assert.is_not_nil(check(obj(32)))
    assert.is_nil(check(obj(33)))
    local function elite(t) t.Geo.IsEliteQuest = function() return true end end
    assert.is_not_nil(check(obj(28), elite))
    assert.is_nil(check(obj(29), elite))
    assert.is_nil(check(obj(20), function(t)
      elite(t)
      t.ns.Settings().noElite = true
    end))
  end)
  it("brings every step of the city first", function()
    local near = check(M.gameStep("take", 2, 3000), function(t)
      t.Geo.ZoneIdAt = function(p) return p.x < 4000 and 1453 or nil end
    end)
    assert.is_true(near.keys["take:2:nil"])
    assert.are.equal(1453, near.city)
  end)
  it("checks every 3 s", function()
    local env, ns, log = M.session()
    local tickers = {}
    env.C_Timer.NewTicker = function(interval, fn) tickers[#tickers + 1] = { interval = interval, fn = fn } end
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    log.fire("PLAYER_LOGIN")
    local calls = 0
    ns.CP.NearbyCheck = function() calls = calls + 1 end
    for _, tk in ipairs(tickers) do
      if tk.interval == 3 then tk.fn() end
    end
    assert.are.equal(1, calls)
  end)
end)
