-- Roadbook computation, the order rules of the quests (spec 003: FR-035 to FR-041).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

local RS = M.solver()

-- The prepared problem of these fact steps (quests: id = extra of M.quest) and its order rules.
local function prepare(quests, steps, extra)
  local qs = {}
  for id, q in pairs(quests) do qs[id] = M.quest(q) end
  local e = { quests = qs, steps = steps }
  for k, v in pairs(extra or {}) do e[k] = v end
  local P = M.problem(RS, e)
  return P, RS.Order.Rules(P)
end

local function has(list, x)
  for _, v in ipairs(list or {}) do if v == x then return true end end
  return false
end

local function obj(id, x, kind, extra)
  local st = M.step("obj", id, x, { objective = { kind = kind, count = 1 } })
  for k, v in pairs(extra or {}) do st[k] = v end
  return st
end

describe("FR-035 pick-up first, turn-in last [004 FR-010]", function()
  it("puts every step after the pick-up and the turn-in after all", function()
    local _, R = prepare({ [1] = {} }, { M.step("take", 1, 0), obj(1, 10, "kill"), obj(1, 20, "buy"),
      obj(1, 30, "kill"), M.step("turnin", 1, 40) })
    assert.is_nil(R.pred[1])
    for i = 2, 5 do assert.is_true(has(R.pred[i], 1)) end
    for i = 2, 4 do assert.is_true(has(R.pred[5], i)) end
  end)
  it("puts the objectives after every pick-up place, no rule between the places", function()
    local _, R = prepare({ [1] = {} }, { M.step("take", 1, 0, { place = 1, places = 2 }),
      M.step("take", 1, 300, { place = 2, places = 2 }), obj(1, 10, "kill"), M.step("turnin", 1, 40) })
    assert.is_true(has(R.pred[3], 1) and has(R.pred[3], 2))
    assert.is_false(has(R.pred[2], 1))
    assert.is_false(has(R.pred[1], 2))
  end)
  it("turns in after the objectives outside a visit holding the pick-up and the turn-in (004 FR-010)", function()
    local inside = { c = 0, x = 50, y = 0, instance = "H" }
    local P, R = prepare({ [1] = {} }, { M.step("take", 1, 0, { points = { inside }, instance = "H" }),
      obj(1, 500, "kill"), M.step("turnin", 1, 0, { points = { inside }, instance = "H" }) })
    assert.are.same({ "dungeon", "obj", "dungeon" }, { P.placed[1].kind, P.placed[2].kind, P.placed[3].kind })
    assert.is_true(has(R.pred[2], 1) and has(R.pred[3], 2))
  end)
end)

describe("FR-036 objectives free [004 FR-015]", function()
  it("sets no rule between a quest's objectives, a purchase included", function()
    local _, R = prepare({ [1] = { inLog = true } }, { obj(1, 10, "kill"), obj(1, 20, "buy"), obj(1, 30, "kill"),
      M.step("turnin", 1, 40) })
    for a = 1, 3 do
      for b = 1, 3 do assert.is_false(has(R.pred[b], a)) end
    end
  end)
end)

describe("FR-037 escort bound to its pick-up [004 FR-021]", function()
  it("glues the escort to its pick-ups", function()
    local _, R = prepare({ [3] = {} }, { M.step("take", 3, 0), obj(3, 1000, "place", { escort = true,
      glue = true }), M.step("turnin", 3, 40) })
    assert.are.same({ 1 }, R.glue[2])
  end)
  it("allows no step between them", function()
    local P = prepare({ [1] = {}, [2] = {} }, { M.step("take", 1, 0), obj(1, 100, "place", { escort = true,
      glue = true }), M.step("take", 2, 50) })
    local s = P.placed
    assert.is_false(RS.Order.Valid(P, { P.start, s[1], s[3], s[2] }))
    assert.is_true(RS.Order.Valid(P, { P.start, s[1], s[2], s[3] }))
  end)
  it("is not glued to a pick-up inside a dungeon", function()
    local inside = { c = 0, x = 0, y = 0, instance = "G" }
    local _, R = prepare({ [3] = {} }, { M.step("take", 3, 0, { points = { inside }, instance = "G" }),
      obj(3, 1000, "place", { escort = true, glue = true }), M.step("turnin", 3, 40) })
    assert.is_nil(R.glue[2])
  end)
end)

describe("FR-038 prerequisites before every pick-up [004 FR-008]", function()
  local function rules(inLog)
    local steps = { M.step("turnin", 1, 100), M.step("turnin", 2, 200) }
    if not inLog then steps[#steps + 1] = M.step("take", 3, 300) end
    steps[#steps + 1] = M.step("turnin", 3, 400)
    local _, R = prepare({ [1] = { inLog = true }, [2] = { inLog = true },
      [3] = { inLog = inLog, prereq = { all = { 1, 2 }, any = {} } } }, steps)
    return R
  end
  it("turns in every prerequisite of the list before the pick-up of its follow-up", function()
    local R = rules(false)
    assert.is_true(has(R.pred[3], 1) and has(R.pred[3], 2))
  end)
  it("sets no rule for a follow-up already picked up", function()
    local R = rules(true)
    assert.is_false(has(R.pred[3], 1))
  end)
end)

describe("FR-039 cycle: rule dropped, warning", function()
  it("drops the rule closing a cycle and warns on its quest", function()
    local _, R = prepare({ [1] = {}, [2] = {}, [3] = {} }, { M.step("take", 1, 5000), M.step("take", 2, 6000),
      M.step("take", 3, 10) }, { rules = { { 2, 1 }, { 1, 2 }, { 1, 3 } } })
    assert.are.same({ 2 }, R.pred[1])
    assert.is_nil(R.pred[2])
    assert.are.same({ 1 }, R.pred[3])
    assert.are.same({ { id = 2, code = "order" } }, R.warnings)
  end)
  it("marks the quest in the list", function()
    local _, ns = M.session()
    ns.Geo.FromSolver = function() return {}, {} end
    local t = { id = 2 }
    ns.Geo.ListRoute({}, { leftOut = {}, warnings = { { id = 2, code = "order" } } }, { tasks = { t } })
    assert.is_true(t.orderWarn)
  end)
end)

describe("FR-040 pick-up below its level [004 FR-005][004 FR-006]", function()
  local function evaluate(steps, reqLevel)
    local P = prepare({ [1] = {} }, steps) -- prepared reachable, then out of reach (left out otherwise)
    P.quests[1].reqLevel = reqLevel
    local route = { P.start }
    for _, st in ipairs(P.placed) do route[#route + 1] = st end
    return RS.Simulate.Evaluate(P, route, M.ctx(RS))
  end
  it("makes a route with a pick-up below its required level infeasible, no penalty", function()
    local res = evaluate({ M.step("take", 1, 100) }, 32)
    assert.is_false(res.feasible)
    assert.are.equal(math.huge, RS.Simulate.Value(res))
    assert.is_true(evaluate({ M.step("take", 1, 100) }, 30).feasible)
  end)
  it("checks a pick-up inside a dungeon visit too (KD-002)", function()
    local inside = { c = 0, x = 100, y = 0, instance = "G" }
    assert.is_false(evaluate({ M.step("take", 1, 0, { points = { inside }, instance = "G" }) }, 40).feasible)
  end)
  it("leaves out a quest whose level is not reached, with its reason", function()
    local out = RS.Plan.Run(M.facts({ quests = { [1] = M.quest({ reqLevel = 32 }) },
      steps = { M.step("take", 1, 100) } }), M.ctx(RS, { maxEvals = 200 }))
    assert.are.same({ 1, "level" }, { out.leftOut[1].id, out.leftOut[1].code })
    assert.are.equal(0, #out.route)
  end)
  it("reads the required level", function()
    local _, ns, _, fake = M.gameData()
    local Geo = ns.Geo
    Geo.StartPlaces = function() return nil end
    Geo.IsEscort = function() return false end
    Geo.SkillNeed = function() return nil end
    for id, req in pairs({ [1] = 32, [2] = 28 }) do
      fake.quest[id] = { requiredLevel = req }
      Geo.targets[id] = { start = { pt(0) }, finish = { pt(100) }, missing = 0 }
    end
    assert.are.equal(32, Geo.CustomTask({ id = 1, title = "a" }, 30, {}).reqLevel)
    assert.is_nil(Geo.CustomTask({ id = 2, title = "b" }, 30, {}).reqLevel)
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
    assert.is_true(near.keys["take:2"])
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
    local function objective(level)
      return M.gameStep("obj", 2, 100, { task = { id = 2, title = "q2", level = level } })
    end
    assert.is_not_nil(check(objective(32)))
    assert.is_nil(check(objective(33)))
    local function elite(t) t.Geo.IsEliteQuest = function() return true end end
    assert.is_not_nil(check(objective(28), elite))
    assert.is_nil(check(objective(29), elite))
    assert.is_nil(check(objective(20), function(t)
      elite(t)
      t.ns.Settings().noElite = true
    end))
  end)
  it("brings every step of the city first", function()
    local near = check(M.gameStep("take", 2, 3000), function(t)
      t.Geo.ZoneIdAt = function(p) return p.x < 4000 and 1453 or nil end
    end)
    assert.is_true(near.keys["take:2"])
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
