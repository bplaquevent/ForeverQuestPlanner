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
end)
