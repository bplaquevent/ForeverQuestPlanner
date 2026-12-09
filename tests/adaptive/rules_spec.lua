-- Adaptive following (specs/005-adaptive-following): what may come first is the solver's alone, US3.
local S = dofile("tests/solver/support.lua")
local RS = S.solver()
local Plan = RS.Plan

local function quest(extra)
  local q = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  for k, v in pairs(extra or {}) do q[k] = v end
  return q
end

local function step(kind, id, x, key, extra)
  local s = { kind = kind, quest = id, points = { S.pt(x) }, key = key }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

describe("FR-006 only the solver's rules", function()
  it("never brings a turn-in before the objective of its quest, even next to it", function()
    local P = Plan.Prepare(S.facts({ player = { pos = S.pt(300) }, quests = { [1] = quest() }, steps = {
      step("take", 1, 0, "t1"), step("obj", 1, 6000, "o1", { objective = { kind = "kill", count = 1 } }),
      step("turnin", 1, 300, "u1") } }))
    local out = Plan.Improve(P, { "t1", "o1", "u1" }, S.ctx(RS))
    assert.is_true(out.best < math.huge)
    assert.are.equal(out.saved, out.best)
    assert.are.same({ math.huge }, { (Plan.Improve(P, { "t1", "u1", "o1" }, S.ctx(RS))).saved })
  end)
  it("brings first the objective of a quest well above the level when it saves time", function()
    local high = quest({ qLevel = 36, reqLevel = 20 })
    local P = Plan.Prepare(S.facts({ player = { pos = S.pt(6000) }, quests = { [1] = quest(), [2] = high }, steps = {
      step("take", 1, 0, "t1"), step("turnin", 1, 300, "u1"), step("take", 2, 6000, "t2"),
      step("obj", 2, 6100, "o2", { objective = { kind = "kill", count = 1 } }), step("turnin", 2, 6200, "u2") } }))
    local out = Plan.Improve(P, { "t1", "u1", "t2", "o2", "u2" }, S.ctx(RS))
    assert.is_true(out.saved - out.best >= 30)
  end)
end)
