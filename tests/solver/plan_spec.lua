-- The new solver's entry (specs/004-solver-rewrite, contracts/route-solver.md).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Plan = RS.Plan
local pt = M.pt

local function q(extra)
  local out = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do out[k] = v end
  return out
end

local function inside(x, d)
  local p = pt(x)
  p.instance = d or 7
  return p
end

describe("Plan.Inside", function()
  it("does a step outside when it can, else inside its first point's dungeon", function()
    local points, instance = Plan.Inside({ inside(1), pt(2), inside(3) })
    assert.are.same({ 1, 2, nil }, { #points, points[1].x, instance })
    points, instance = Plan.Inside({ inside(1), inside(2, 8), inside(3) })
    assert.are.same({ 2, 1, 3, 7 }, { #points, points[1].x, points[2].x, instance })
    assert.are.same({ {} }, { Plan.Inside(nil) })
  end)
end)

describe("Plan.Prepare", function()
  it("keeps the quests not left out, copies their steps, places them with their visits", function()
    local steps = { { kind = "service", points = { pt(5) } }, { kind = "take", quest = 1, points = { pt(10) } },
      { kind = "take", quest = 2, points = { pt(20) } }, { kind = "obj", quest = 1, points = { inside(30) } },
      { kind = "turnin", quest = 1, points = { pt(40) } }, { kind = "turnin", quest = 2, points = { pt(50) } } }
    local f = M.facts({ quests = { [1] = q(), [2] = q({ reqLevel = 50 }) }, steps = steps,
      rules = { { 1, 2 }, { 1, 3 }, { 2, 5 } }, ban = { mode = "boat" } })
    local P = Plan.Prepare(f)
    assert.are.same({ { id = 2, code = "level", args = { 50, 30 } } }, P.leftOut)
    assert.are.equal(4, #P.steps)
    assert.are_not.equal(steps[2], P.steps[2])
    assert.is_nil(steps[2].at)
    assert.are.same({ { 1, 2 }, { 2, 4 } }, P.factRules)
    assert.are.same({ "service", "take", "dungeon", "turnin" }, { P.placed[1].kind, P.placed[2].kind, P.placed[3].kind,
      P.placed[4].kind })
    assert.are.equal(1, #P.placed[3].cands)
    assert.are.same({}, P.warnings)
    assert.are.same({ "start", 0, 7, "boat" }, { P.start.kind, P.start.p.x, P.speed, P.ban.mode })
    assert.is_truthy(P.net0)
    assert.are.equal(P.rules, RS.Order.Rules(P))
  end)
  it("keeps the incumbent of the facts (spec 005)", function()
    local f = M.facts({ incumbent = { "a", "b" } })
    assert.are.same({ "a", "b" }, Plan.Prepare(f).incumbent)
    assert.is_nil(Plan.Prepare(M.facts()).incumbent)
  end)
end)

local walk = 1.35 / 7

local function step(kind, quest, x, extra)
  local s = { kind = kind, quest = quest, points = { pt(x) } }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local function ctx(extra) return M.ctx(RS, extra) end

local function kinds(result)
  local out = {}
  for _, e in ipairs(result.route) do out[#out + 1] = e.step.kind end
  return table.concat(out, " ")
end

local flights = { nodes = { { id = 1, name = "A", p = pt(0), known = true }, { id = 2, name = "B", p = pt(6000),
  known = true } }, edges = { { 1, 2, 6000 }, { 2, 1, 6000 } } }

describe("Plan.Result", function()
  it("gives each step its figures and boardings, the totals and the stats", function()
    local f = M.facts({ quests = { [1] = q() }, steps = { step("take", 1, 6000), step("turnin", 1, 6100) },
      world = flights })
    local out = Plan.Run(f, ctx())
    local e = out.route[1]
    assert.are.same({ "take", 6000, 10 }, { e.step.kind, e.point.x, e.onSpot })
    assert.are.same({ "flight", "A", "B" }, { e.legs[1].mode, e.legs[1].fromName, e.legs[1].toName })
    assert.near(e.endAt + 100 * walk + 10, out.total, 1e-9)
    assert.are.same({}, out.route[2].legs)
    assert.are.same({ 100, 100, 0, 30 }, { out.xp, out.questXP, out.mobXP, out.levelAtEnd })
    assert.are.same({ {}, {}, "done" }, { out.leftOut, out.warnings, out.stats.stoppedBy })
    assert.is_true(out.stats.evaluations > 0)
    assert.are.equal("evaluations", Plan.Run(f, ctx({ maxEvals = 1 })).stats.stoppedBy)
    local clock = 0
    local timed = ctx({ clock = function()
      clock = clock + 10
      return clock
    end })
    assert.are.equal("time", Plan.Run(f, timed).stats.stoppedBy)
  end)
end)

describe("Plan.Run", function()
  it("leaves out with \"order\" a quest whose steps found no place, and plans the rest", function()
    local f = M.facts({ quests = { [1] = q(), [2] = q() }, steps = { step("take", 1, 100), step("turnin", 1, 200),
      step("take", 2, 300), step("turnin", 2, 400) } })
    local Construct = RS.Search.Construct
    RS.Search.Construct = function(X, r, noise)
      local route, stuck = Construct(X, r, noise)
      if X.P.quests[2] and #X.P.placed == 4 then return route, { 2 } end
      return route, stuck
    end
    local out = Plan.Run(f, ctx())
    RS.Search.Construct = Construct
    assert.are.same({ { id = 2, code = "order" } }, out.leftOut)
    assert.are.equal("take turnin", kinds(out))
  end)
end)

describe("Plan.ExtraKey", function()
  it("is the search's key of a flight path or a bind (Search.ExtraKey)", function()
    assert.are.equal(RS.Search.ExtraKey("fm", 3), Plan.ExtraKey("fm", 3))
    assert.are.equal(RS.Search.ExtraKey("bind", pt(10)), Plan.ExtraKey("bind", pt(10)))
  end)
end)

describe("Plan.Run with an incumbent (spec 005)", function()
  local function keyed(incumbent)
    return M.facts({ quests = { [1] = q(), [2] = q() }, incumbent = incumbent, steps = {
      step("take", 1, 100, { key = "t1" }), step("turnin", 1, 200, { key = "u1" }),
      step("take", 2, 1000, { key = "t2" }), step("turnin", 2, 1100, { key = "u2" }) } })
  end
  it("says the saved order was kept when nothing is better, never gives a worse route", function()
    local out = Plan.Run(keyed({ "t1", "u1", "t2", "u2" }), ctx())
    assert.is_true(out.kept)
    out = Plan.Run(keyed({ "t2", "u2", "t1", "u1" }), ctx())
    assert.is_false(out.kept)
    assert.near(1100 * walk + 40, out.total, 1e-9)
  end)
  it("gives no kept without incumbent", function()
    local out = Plan.Run(keyed(nil), ctx())
    assert.is_nil(out.kept)
    assert.near(1100 * walk + 40, out.total, 1e-9)
  end)
end)

describe("US1 scenario 4: same facts, same evaluations, same route", function()
  it("gives the same route twice", function()
    local steps = {}
    for i = 1, 4 do
      steps[#steps + 1] = step("take", i, i * 337 % 1000)
      steps[#steps + 1] = step("turnin", i, i * 811 % 1000)
    end
    local f = M.facts({ quests = { [1] = q(), [2] = q(), [3] = q(), [4] = q() }, steps = steps })
    local a, b = Plan.Run(f, ctx({ maxEvals = 300 })), Plan.Run(f, ctx({ maxEvals = 300 }))
    assert.are.equal(a.total, b.total)
    for i, e in ipairs(a.route) do assert.are.equal(e.step.key or e.step.kind .. tostring(e.step.quest),
      b.route[i].step.key or b.route[i].step.kind .. tostring(b.route[i].step.quest)) end
  end)
end)

describe("FR-001 spec 003's rules kept", function()
  it("kills the 7 monsters left of 10, then turns in (spec 003 US1 scenario 1)", function()
    local monsters = { { level = 30, rank = 0, n = 5, spawns = { pt(500) } } }
    local f = M.facts({ quests = { [1] = q({ inLog = true }) }, steps = {
      step("obj", 1, 500, { objective = { kind = "kill", count = 7, monsters = monsters } }), step("turnin", 1, 0) } })
    local out = Plan.Run(f, ctx())
    assert.are.equal("obj turnin", kinds(out))
    assert.are.equal(7 * 30, out.route[1].onSpot)
  end)
  it("gives the same route on the same facts (spec 003 US6 scenario 1)", function()
    local f = M.facts({ quests = { [1] = q(), [2] = q() }, steps = { step("take", 1, 900), step("take", 2, 100),
      step("turnin", 1, 0), step("turnin", 2, 1000) } })
    assert.are.equal(kinds(Plan.Run(f, ctx())), kinds(Plan.Run(f, ctx())))
    assert.are.equal(Plan.Run(f, ctx()).total, Plan.Run(f, ctx()).total)
  end)
end)

describe("Plan.Travel", function()
  it("gives the way's time and boardings", function()
    local W = RS.World.Build(flights, M.facts().settings)
    local net = Plan.Network(W, { [1] = true, [2] = true }, 7)
    local t, legs = Plan.Travel(W, net, 30, pt(0), pt(6000))
    assert.are.same({ 230, "flight" }, { t, legs[1].mode })
    t, legs = Plan.Travel(W, net, 30, pt(0), pt(100))
    assert.near(100 * walk, t, 1e-9)
    assert.are.same({}, legs)
  end)
end)

describe("Plan.Legs", function()
  it("gives the boardings of a leg", function()
    local W = RS.World.Build(flights, M.facts().settings)
    local net = Plan.Network(W, { [1] = true, [2] = true }, 7)
    assert.are.equal("B", Plan.Legs(W, net, 30, pt(0), pt(6000))[1].toName)
  end)
end)

describe("Plan.Network", function()
  it("builds the network of the known flight points, without the skipped transport", function()
    local W = RS.World.Build(flights, M.facts().settings)
    local net = Plan.Network(W, { [1] = true, [2] = true }, 7, { mode = "flight", from = pt(0) })
    assert.near(6000 * walk, Plan.Travel(W, net, 30, pt(0), pt(6000)), 1e-9)
  end)
end)

describe("Plan.QuestXP", function()
  it("is the quest's XP at that level", function()
    assert.are.equal(500, Plan.QuestXP({ qLevel = 20, baseXP = 1000 }, 30, 60))
  end)
end)

describe("Plan.LevelReach", function()
  it("is the highest level reached before each quest", function()
    local f = M.facts({ player = { level = 30, xp = 0, xpMax = 1000 },
      quests = { [1] = q({ baseXP = 1200 }), [2] = q() } })
    f.xpTable = { [30] = 1000, [31] = 2000 }
    assert.are.same({ 30, 31 }, { Plan.LevelReach(f)[1], Plan.LevelReach(f)[2] })
  end)
end)

describe("FR-003 one source", function()
  it("gives the Roadbook's travel to the game and the quest XP of the XP rules", function()
    local f = M.facts({ quests = { [1] = q() }, steps = { step("take", 1, 6000), step("turnin", 1, 6100) },
      world = flights })
    local out = Plan.Run(f, ctx())
    local P = Plan.Prepare(f)
    assert.near(out.route[1].travel, (Plan.Travel(P.W, P.net0, 30, pt(0), pt(6000))), 1e-9)
    assert.are.equal(RS.XP.Quest(20, 1000, 30, 60), Plan.QuestXP({ qLevel = 20, baseXP = 1000 }, 30, 60))
  end)
end)

-- facts with every table refusing a new key (__newindex), and a deep copy to compare a changed value with.
local function frozen(t, seen)
  seen = seen or {}
  if type(t) ~= "table" or seen[t] then return t end
  seen[t] = true
  for _, v in pairs(t) do frozen(v, seen) end
  return setmetatable(t, { __newindex = function(_, k) error("facts written: " .. tostring(k)) end })
end

local function copy(t, seen)
  seen = seen or {}
  if type(t) ~= "table" then return t end
  if seen[t] then return seen[t] end
  local out = {}
  seen[t] = out
  for k, v in pairs(t) do out[k] = copy(v, seen) end
  return out
end

describe("FR-025 the solver writes no saved data", function()
  it("plans frozen facts, keeping their rules and the skipped transport, without changing them", function()
    -- 1: take at B (x = 6000, a flight away), 2: near-first rule: the service (x = 6100) before the take.
    local f = M.facts({ quests = { [1] = q() }, steps = { step("take", 1, 6000), step("turnin", 1, 6050),
      { kind = "service", points = { pt(6100) } } }, world = flights,
      ban = { mode = "flight", from = pt(0), to = pt(6000) } })
    f.rules = { { 3, 1 } }
    local before = copy(f)
    frozen(f)
    local out = Plan.Run(f, ctx())
    assert.are.same(before, copy(f))
    assert.are.equal("service take turnin", kinds(out))
    assert.are.same({}, out.route[1].legs)
    assert.near(6100 * walk, out.route[1].travel, 1e-9)
    local free = M.facts({ quests = { [1] = q() }, steps = { step("take", 1, 6000), step("turnin", 1, 6050),
      { kind = "service", points = { pt(6100) } } }, world = flights })
    local plain = Plan.Run(free, ctx())
    assert.are.equal("flight", plain.route[1].legs[1].mode)
    assert.are.equal("take turnin service", kinds(plain))
  end)
end)

describe("Plan.Reposition", function()
  it("moves the problem to the position: player and start, nothing else", function()
    local P = Plan.Prepare(M.facts({ quests = { [1] = q() }, steps = { step("take", 1, 100, { key = "t1" }),
      step("turnin", 1, 200, { key = "u1" }) } }))
    local player, W, net0, placed = P.player, P.W, P.net0, P.placed
    assert.are.equal(P, Plan.Reposition(P, pt(5000)))
    assert.are.equal(5000, P.player.pos.x)
    assert.are.equal(5000, P.start.p.x)
    assert.are.equal(0, player.pos.x)
    assert.are.equal(0, P.facts.player.pos.x)
    assert.are.same({ W, net0, placed }, { P.W, P.net0, P.placed })
    local res = RS.Simulate.Evaluate(P, { P.start, P.placed[1], P.placed[2] }, ctx())
    assert.near(4900 * walk, res.travel[2], 1e-9)
  end)
end)

describe("Plan.Improve", function()
  -- Group A at x 0-300 (quest 1), group B at x 6000-6500 (quest 2); the player at x 100.
  local function groups()
    return Plan.Prepare(M.facts({ player = { pos = pt(100) }, quests = { [1] = q(), [2] = q() }, steps = {
      step("take", 1, 0, { key = "t1" }), step("turnin", 1, 300, { key = "u1" }),
      step("take", 2, 6000, { key = "t2" }), step("turnin", 2, 6500, { key = "u2" }) } }))
  end
  it("compares the saved order with the best one found from it", function()
    local out = Plan.Improve(groups(), { "t2", "u2", "t1", "u1" }, ctx())
    assert.is_true(out.saved < math.huge)
    assert.near(6600 * walk, out.saved - out.best, 1e-6)
    assert.is_true(out.evaluations >= 2)
  end)
  it("finds nothing better when the saved order is the best", function()
    local out = Plan.Improve(groups(), { "t1", "u1", "t2", "u2" }, ctx())
    assert.are.equal(out.saved, out.best)
  end)
  it("gives nil and \"mismatch\" when the keys are not the placed steps", function()
    assert.are.same({ nil, "mismatch" }, { Plan.Improve(groups(), { "t2", "u2", "t1" }, ctx()) })
  end)
  it("counts an order that breaks a rule as infinite, and a feasible one found as a gain", function()
    local out = Plan.Improve(groups(), { "u1", "t1", "t2", "u2" }, ctx())
    assert.are.equal(math.huge, out.saved)
    assert.is_true(out.best < math.huge)
  end)
  it("stops at the context's limits", function()
    local out = Plan.Improve(groups(), { "t2", "u2", "t1", "u1" }, ctx({ maxEvals = 3 }))
    assert.is_true(out.evaluations >= 1 and out.evaluations <= 50)
  end)
end)
