-- The mandatory rules of the new solver (specs/004-solver-rewrite: US2, FR-006 to FR-010, FR-015; spec 003
-- FR-035, FR-037 to FR-039).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Order = RS.Order
local pt = M.pt

local function step(kind, quest, extra)
  local s = { kind = kind, quest = quest, points = { pt(0) } }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local function q(extra)
  local out = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do out[k] = v end
  return out
end

-- The prepared problem of these steps: placed by Order.Visits, with the facts' rules.
local function prepared(steps, quests, factRules)
  quests = quests or {}
  local P = { steps = steps, quests = quests, factRules = factRules }
  P.placed = Order.Visits(steps, quests)
  return P
end

-- A route of the placed steps, by their index, after the start.
local function route(P, ...)
  local r = { { kind = "start" } }
  for _, ci in ipairs({ ... }) do r[#r + 1] = P.placed[ci] end
  return r
end

-- Level 30, 1000 XP to level 31.
local function facts(quests, steps)
  return M.facts({ player = { level = 30, xp = 0, xpMax = 1000 }, xpTable = { [30] = 1000, [31] = 2000 },
    quests = quests, steps = steps })
end

local function takeAndTurnIn(...)
  local steps = {}
  for _, id in ipairs({ ... }) do
    steps[#steps + 1] = step("take", id)
    steps[#steps + 1] = step("turnin", id)
  end
  return steps
end

describe("Order.ListOrder", function()
  it("gives the quests in the order of their first step", function()
    local f = facts({ [1] = q(), [2] = q() }, { step("take", 2), step("service"), step("take", 1), step("turnin", 2),
      step("take", 9) })
    assert.are.same({ 2, 1 }, Order.ListOrder(f))
  end)
end)

describe("Order.Holds", function()
  it("finds a value in a list", function()
    assert.is_true(Order.Holds({ 1, 2 }, 2))
    assert.is_false(Order.Holds(nil, 2))
  end)
end)

describe("Order.MissingPrereq", function()
  it("is a prerequisite of all left out, or the first of a group all left out", function()
    assert.are.equal(2, Order.MissingPrereq(q({ prereq = { all = { 1, 2 }, any = {} } }), { [2] = true }))
    assert.are.equal(3, Order.MissingPrereq(q({ prereq = { all = {}, any = { 3, 4 } } }), { [3] = true, [4] = true }))
    assert.is_nil(Order.MissingPrereq(q({ prereq = { all = {}, any = { 3, 4 } } }), { [3] = true }))
    assert.is_nil(Order.MissingPrereq({}, {}))
  end)
end)

describe("Order.Out", function()
  it("marks the quest left out with its reason", function()
    local S = { left = {}, leftOut = {} }
    Order.Out(S, 5, "needs", { 4 })
    assert.is_true(S.left[5])
    assert.are.same({ { id = 5, code = "needs", args = { 4 } } }, S.leftOut)
  end)
end)

describe("Order.LeftOut", function()
  it("keeps every quest in the list's order when nothing leaves one out", function()
    local kept, leftOut = Order.LeftOut(facts({ [1] = q(), [2] = q() }, takeAndTurnIn(2, 1)))
    assert.are.same({ 2, 1 }, kept)
    assert.are.same({}, leftOut)
  end)
end)

describe("Order.LeftOut: quests the search could not place", function()
  it("leaves them out first with \"order\", their follow-ups after", function()
    local quests = { [1] = q(), [2] = q({ prereq = { all = { 1 }, any = {} } }) }
    local kept, leftOut = Order.LeftOut(facts(quests, takeAndTurnIn(1, 2)), { [1] = true })
    assert.are.same({}, kept)
    assert.are.same({ { id = 1, code = "order" }, { id = 2, code = "needs", args = { 1 } } }, leftOut)
  end)
end)

describe("FR-009 exclusive quests", function()
  it("keeps the first in the list, whichever side tells the exclusion", function()
    local kept, leftOut = Order.LeftOut(facts({ [1] = q({ exclusive = { 2 } }), [2] = q() }, takeAndTurnIn(1, 2)))
    assert.are.same({ 1 }, kept)
    assert.are.same({ { id = 2, code = "excluded", args = { 1 } } }, leftOut)
    kept = Order.LeftOut(facts({ [1] = q({ exclusive = { 2 } }), [2] = q() }, takeAndTurnIn(2, 1)))
    assert.are.same({ 2 }, kept)
  end)
  it("does not exclude by a quest left out", function()
    local quests = { [1] = q({ exclusive = { 2 } }), [2] = q({ exclusive = { 1, 3 } }), [3] = q({ exclusive = { 2 } }) }
    local kept = Order.LeftOut(facts(quests, takeAndTurnIn(1, 2, 3)))
    assert.are.same({ 1, 3 }, kept)
  end)
end)

describe("FR-006 required level mandatory", function()
  it("leaves out a quest whose level is not reached even with every other quest first", function()
    local kept, leftOut = Order.LeftOut(facts({ [1] = q({ baseXP = 500 }), [2] = q({ reqLevel = 31 }) },
      takeAndTurnIn(1, 2)))
    assert.are.same({ 1 }, kept)
    assert.are.same({ { id = 2, code = "level", args = { 31, 30 } } }, leftOut)
    kept = Order.LeftOut(facts({ [1] = q({ baseXP = 1200 }), [2] = q({ reqLevel = 31 }) }, takeAndTurnIn(1, 2)))
    assert.are.same({ 1, 2 }, kept)
  end)
  it("keeps a quest in the log whatever its level", function()
    local kept = Order.LeftOut(facts({ [1] = q({ reqLevel = 40, inLog = true }) }, { step("turnin", 1) }))
    assert.are.same({ 1 }, kept)
  end)
end)

describe("FR-007 follow-ups of a left-out quest", function()
  it("leaves out the follow-ups, until nothing changes", function()
    local quests = { [1] = q({ reqLevel = 35 }), [2] = q({ prereq = { all = { 1 }, any = {} } }),
      [3] = q({ prereq = { all = { 2 }, any = {} } }), [4] = q({ prereq = { all = {}, any = { 1, 5 } } }), [5] = q() }
    local kept, leftOut = Order.LeftOut(facts(quests, takeAndTurnIn(1, 2, 3, 4, 5)))
    assert.are.same({ 4, 5 }, kept)
    assert.are.same({ { id = 1, code = "level", args = { 35, 30 } }, { id = 2, code = "needs", args = { 1 } },
      { id = 3, code = "needs", args = { 2 } } }, leftOut)
  end)
end)

describe("Order.Phase", function()
  it("orders a quest's steps", function()
    assert.are.same({ -1, 0, 1, 1, 2 }, { Order.Phase(step("skill", 1, { atPickUp = true })),
      Order.Phase(step("take", 1)),
      Order.Phase(step("obj", 1)), Order.Phase(step("skill", 1)), Order.Phase(step("turnin", 1)) })
  end)
end)

describe("Order.Offsets", function()
  it("needs a later visit when a step outside comes between two inside", function()
    local t, o, f = step("take", 1, { instance = 5 }), step("obj", 1), step("turnin", 1, { instance = 5 })
    local offsets, last, enters = Order.Offsets({ t, o, f }, 5)
    assert.are.same({ 0, 1, 1, false }, { offsets[t], offsets[f], last, enters })
    assert.is_nil(offsets[o])
    t = step("take", 1)
    o = step("obj", 1, { instance = 5 })
    offsets, last, enters = Order.Offsets({ t, o, f }, 5)
    assert.are.same({ 0, 0, 0, true }, { offsets[o], offsets[f], last, enters })
    offsets, last, enters = Order.Offsets({ t }, 5)
    assert.are.same({ {}, 0, false }, { offsets, last, enters })
  end)
end)

describe("Order.Wave", function()
  local function V(steps, quests)
    local byQuest = {}
    for _, s in ipairs(steps) do
      byQuest[s.quest] = byQuest[s.quest] or {}
      table.insert(byQuest[s.quest], s)
    end
    return { byQuest = byQuest, quests = quests, wave = {} }
  end
  local follows = { [1] = q(), [2] = q({ prereq = { all = { 1 }, any = {} } }) }
  it("goes to a later visit after a prerequisite turned in outside", function()
    local v = V({ step("take", 1), step("obj", 1, { instance = 5 }), step("turnin", 1),
      step("take", 2, { instance = 5 }), step("turnin", 2, { instance = 5 }) }, follows)
    assert.are.same({ 0, 1 }, { Order.Wave(v, 1, 5, 0), Order.Wave(v, 2, 5, 0) })
  end)
  it("shares the visit of a prerequisite turned in there, unless picked up outside", function()
    local steps = { step("take", 1, { instance = 5 }), step("turnin", 1, { instance = 5 }),
      step("take", 2, { instance = 5 }), step("turnin", 2, { instance = 5 }) }
    assert.are.equal(0, Order.Wave(V(steps, follows), 2, 5, 0))
    steps[3] = step("take", 2)
    assert.are.equal(1, Order.Wave(V(steps, follows), 2, 5, 0))
  end)
  it("stops on prerequisites in a cycle", function()
    local quests = { [1] = q({ prereq = { all = { 2 }, any = {} } }), [2] = q({ prereq = { all = {}, any = { 1 } } }) }
    local v = V({ step("obj", 1, { instance = 5 }), step("turnin", 1), step("obj", 2, { instance = 5 }),
      step("turnin", 2) }, quests)
    assert.are.equal(2, Order.Wave(v, 1, 5, 0))
    assert.are.equal(1, Order.Wave(V({}, { [1] = q() }), 1, 5, Order.WAVE_DEPTH) + 1)
  end)
end)

describe("Order.Visits", function()
  it("puts every step of a dungeon in one visit, placed where its first step is", function()
    local steps = { step("take", 1), step("obj", 1, { instance = 5 }), step("obj", 2, { instance = 5 }),
      step("turnin", 1), step("turnin", 2, { instance = 5 }) }
    local placed = Order.Visits(steps, { [1] = q(), [2] = q() })
    assert.are.equal(3, #placed)
    assert.are.same({ "take", "dungeon", "turnin" }, { placed[1].kind, placed[2].kind, placed[3].kind })
    assert.are.same({ 1, 2, 2, 3, 2 }, { steps[1].at, steps[2].at, steps[3].at, steps[4].at, steps[5].at })
    assert.are.same({ 5, 0, 3 }, { placed[2].instance, placed[2].wave, #placed[2].members })
    assert.are.equal(steps[2].points, placed[2].points)
  end)
end)

describe("FR-010 a quest's order holds in dungeon visits", function()
  it("turns in at a later visit a quest picked up in one with objectives outside", function()
    local steps = { step("take", 1, { instance = 5 }), step("obj", 1), step("turnin", 1, { instance = 5 }) }
    local P = prepared(steps, { [1] = q() })
    assert.are.equal(3, #P.placed)
    assert.are.same({ 0, 1 }, { P.placed[1].wave, P.placed[3].wave })
    assert.is_true(Order.Valid(P, route(P, 1, 2, 3)))
    assert.is_false(Order.Valid(P, route(P, 3, 2, 1)))
  end)
  it("sets no rule on a visit holding the pick-up and the turn-in", function()
    local P = prepared({ step("take", 1, { instance = 5 }), step("turnin", 1, { instance = 5 }) }, { [1] = q() })
    local R = Order.Rules(P)
    assert.are.equal(1, #P.placed)
    assert.are.same({}, R.pred)
  end)
end)

describe("Order.After", function()
  it("follows the rules back", function()
    local pred = { [3] = { 2 }, [2] = { 1 } }
    assert.is_true(Order.After(pred, 3, 1, {}))
    assert.is_false(Order.After(pred, 1, 3, {}))
  end)
end)

describe("Order.Before", function()
  it("adds a rule once, drops one closing a cycle with one warning per quest", function()
    local R = { pred = {}, warnings = {}, warned = {} }
    Order.Before(R, 1, 2, 7)
    Order.Before(R, 1, 2, 7)
    Order.Before(R, 2, 2, 7)
    assert.are.same({ [2] = { 1 } }, R.pred)
    Order.Before(R, 2, 1, 7)
    Order.Before(R, 2, 1, 7)
    Order.Before(R, 2, 1, nil)
    assert.are.same({ { id = 7, code = "order" } }, R.warnings)
    assert.is_nil(R.pred[1])
  end)
end)

describe("Order.Rules", function()
  it("puts the pick-ups first and the turn-in last, kept", function()
    local steps = { step("take", 1, { place = 1 }), step("take", 1, { place = 2 }), step("obj", 1), step("skill", 1),
      step("turnin", 1) }
    local P = prepared(steps, { [1] = q() })
    local R = Order.Rules(P)
    assert.are.same({ 1, 2 }, R.pred[3])
    assert.are.same({ 1, 2 }, R.pred[4])
    assert.are.same({ 3, 4, 1, 2 }, R.pred[5])
    assert.is_nil(R.pred[1])
    assert.is_nil(R.pred[2])
    assert.are.equal(R, Order.Rules(P))
  end)
  it("raises a profession before the pick-up when the database asks it", function()
    local P = prepared({ step("take", 1), step("skill", 1, { atPickUp = true }), step("turnin", 1) }, { [1] = q() })
    assert.are.same({ 2 }, Order.Rules(P).pred[1])
  end)
  it("gets the source item before the objectives needing it", function()
    local steps = { step("obj", 1, { objective = { kind = "use", needsSource = true } }),
      step("obj", 1, { objective = { kind = "loot", sourceItem = 9 } }), step("turnin", 1) }
    assert.are.same({ 2 }, Order.Rules(prepared(steps, { [1] = q() })).pred[1])
  end)
  it("turns in the prerequisites before the pick-ups, and keeps the facts' rules", function()
    local quests = { [1] = q(), [2] = q({ prereq = { all = { 1, 8 }, any = {} } }), [3] = q() }
    local P = prepared(takeAndTurnIn(1, 2, 3), quests, { { 5, 1 } })
    local R = Order.Rules(P)
    assert.are.same({ 2 }, R.pred[3])
    assert.are.same({ 5 }, R.pred[1])
    assert.are.same({}, R.warnings)
  end)
  it("drops a rule closing a cycle, with an order warning (spec 003 FR-039)", function()
    local quests = { [1] = q(), [2] = q({ prereq = { all = { 1 }, any = {} } }) }
    local P = prepared(takeAndTurnIn(1, 2), quests, { { 4, 1 } })
    local R = Order.Rules(P)
    assert.is_nil(R.pred[1])
    assert.are.same({ { id = 1, code = "order" } }, R.warnings)
  end)
end)

describe("FR-008 one of the \"one of\" prerequisites", function()
  it("needs one of them turned in before the pick-up", function()
    local quests = { [1] = q(), [2] = q(), [3] = q({ prereq = { all = {}, any = { 1, 2 } } }) }
    local P = prepared(takeAndTurnIn(1, 2, 3), quests)
    assert.are.same({ { 2, 4 } }, Order.Rules(P).anyOf[5])
    assert.is_true(Order.Valid(P, route(P, 3, 4, 5, 6, 1, 2)))
    assert.is_false(Order.Valid(P, route(P, 5, 6, 1, 2, 3, 4)))
  end)
end)

describe("FR-015 objectives free between pick-up and turn-in", function()
  it("allows every order of the objectives, purchases included", function()
    local steps = { step("take", 1), step("obj", 1, { objective = { kind = "talk" } }),
      step("obj", 1, { objective = { kind = "buy" } }), step("obj", 1, { objective = { kind = "kill" } }),
      step("turnin", 1) }
    local P = prepared(steps, { [1] = q() })
    assert.is_true(Order.Valid(P, route(P, 1, 2, 3, 4, 5)))
    assert.is_true(Order.Valid(P, route(P, 1, 4, 3, 2, 5)))
    assert.is_false(Order.Valid(P, route(P, 2, 1, 3, 4, 5)))
  end)
end)

describe("Order.Range", function()
  it("comes after the steps needed, one of each group, right after a glued pick-up", function()
    local rules = { pred = { [3] = { 1, 2 } }, anyOf = { [4] = { { 1, 2 } } }, glue = { [5] = { 1, 2 } } }
    assert.are.same({ 4, 6 }, { Order.Range(rules, { ci = 3 }, { [1] = 2, [2] = 4 }, 6) })
    assert.is_nil(Order.Range(rules, { ci = 3 }, { [1] = 2 }, 6))
    assert.are.same({ 2, 6 }, { Order.Range(rules, { ci = 4 }, { [1] = 3, [2] = 2 }, 6) })
    assert.is_nil(Order.Range(rules, { ci = 4 }, {}, 6))
    assert.are.same({ 4, 4 }, { Order.Range(rules, { ci = 5 }, { [1] = 2, [2] = 4 }, 6) })
    assert.is_nil(Order.Range(rules, { ci = 5 }, { [1] = 2 }, 6))
    assert.are.same({ 1, 6 }, { Order.Range(rules, { ci = 9 }, {}, 6) })
  end)
end)

describe("Order.Valid", function()
  it("needs every step needed, placed before", function()
    local P = prepared(takeAndTurnIn(1), { [1] = q() })
    assert.is_true(Order.Valid(P, route(P, 1, 2)))
    assert.is_false(Order.Valid(P, route(P, 2)))
    assert.is_false(Order.Valid(P, route(P, 2, 1)))
  end)
end)

describe("Order.Rules: escorts (spec 003 FR-037, spec 004 FR-021)", function()
  it("glues an escort right after its last pick-up place, what it needs before them", function()
    local steps = { step("service"), step("take", 1, { place = 1 }), step("take", 1, { place = 2 }),
      step("obj", 1, { escort = true, glue = true }), step("turnin", 1) }
    local P = prepared(steps, { [1] = q() }, { { 1, 4 } })
    local R = Order.Rules(P)
    assert.are.same({ 2, 3 }, R.glue[4])
    assert.are.same({ 1 }, R.pred[2])
    assert.are.same({ 1 }, R.pred[3])
    assert.is_true(Order.Valid(P, route(P, 1, 3, 2, 4, 5)))
    assert.is_false(Order.Valid(P, route(P, 1, 2, 3, 5, 4)))
    assert.is_false(Order.Valid(P, route(P, 2, 3, 1, 4, 5)))
  end)
  it("glues an escort timed on its turn-in, not one after a pick-up inside a dungeon", function()
    local P = prepared({ step("take", 1), step("turnin", 1, { escort = true, glue = true }) }, { [1] = q() })
    assert.are.same({ 1 }, Order.Rules(P).glue[2])
    P = prepared({ step("take", 1, { instance = 5 }), step("obj", 1, { escort = true, glue = true }),
      step("turnin", 1) }, { [1] = q() })
    assert.are.same({}, Order.Rules(P).glue)
    P = prepared({ step("obj", 1, { escort = true, glue = true }), step("turnin", 1) }, { [1] = q({ inLog = true }) })
    assert.are.same({}, Order.Rules(P).glue)
  end)
end)
