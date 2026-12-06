-- Roadbook computation, XP and levels (spec 003: FR-031 to FR-034).
local M = dofile("tests/computation/support.lua")
local RS = M.solver()
local XP = RS.XP

-- A kill objective of quest 1: count monsters of that level at x.
local function kill(count, level, x)
  return M.step("obj", 1, x or 0, { objective = { kind = "kill", count = count,
    monsters = { { level = level, rank = 0, n = 5, spawns = { M.pt(x or 0) } } } } })
end

-- The evaluation of the facts' steps in their order.
local function evaluate(extra)
  local P = M.problem(RS, extra)
  local route = { P.start }
  for _, st in ipairs(P.placed) do route[#route + 1] = st end
  return RS.Simulate.Evaluate(P, route, M.ctx(RS)), P
end

describe("FR-031 monster XP", function()
  it("follows the Classic formula around the character's level", function()
    assert.are.equal(95, XP.Mob(10, 10))
    assert.are.equal(114, XP.Mob(10, 14))
    assert.are.equal(54, XP.Mob(10, 7))
    assert.are.equal(0, XP.Mob(10, 4))
    assert.are.equal(27, XP.Mob(10, 5))
    assert.are.equal(190, XP.Mob(10, 10, true))
    assert.are.equal(114, XP.Mob(10, 20))
  end)
  it("gives 0 without a level, and uses the gray level and the ZD table", function()
    assert.are.equal(0, XP.Mob(10, nil))
    assert.are.equal(28, XP.Mob(5, 2))
    assert.are.equal(0, XP.Mob(40, 31))
    assert.are.equal(94, XP.Mob(40, 32))
    assert.are.equal(142, XP.Mob(60, 50))
    assert.are.equal(0, XP.Mob(60, 47))
    assert.are.equal(113, XP.Mob(30, 25))
    assert.are.equal(0, XP.Mob(30, 22))
  end)
  it("counts kills × that XP for an objective, 0 at the maximum level", function()
    local P = M.problem(RS, { quests = { [1] = M.quest({ inLog = true }) }, steps = { kill(10, 10) } })
    assert.are.equal(950, RS.Objectives.XP(P, P.placed[1], 10))
    assert.are.equal(0, RS.Objectives.XP(P, P.placed[1], 60))
  end)
end)

describe("FR-032 quest XP [004 FR-030]", function()
  it("lowers the XP of a quest by the level gap: Forever's fractions", function()
    local got = {}
    for _, L in ipairs({ 25, 26, 27, 28, 29, 30, 40 }) do got[#got + 1] = XP.Quest(20, 1000, L, 60) end
    assert.are.same({ 1000, 800, 600, 500, 500, 500, 500 }, got)
  end)
  it("rounds to 5, 10, 25 or 50", function()
    assert.are.equal(1250, XP.Quest(20, 1234, 20, 60))
    assert.are.equal(85, XP.Quest(20, 87, 20, 60))
    assert.are.equal(430, XP.Quest(20, 433, 20, 60))
    assert.are.equal(775, XP.Quest(20, 777, 20, 60))
    assert.are.equal(975, XP.Quest(20, 1234, 26, 60))
  end)
  it("scales the game's figure, 0 at the maximum level", function()
    local q = { qLevel = 20, baseXP = 1000, xpNow = 1100 }
    assert.are.equal(880, XP.TurnIn(q, 26, 20, 60))
    assert.are.equal(0, XP.TurnIn(q, 60, 20, 60))
  end)
  it("keeps the game's figure when the database gives no XP", function()
    assert.are.equal(700, XP.TurnIn({ qLevel = 20, baseXP = 0, xpNow = 700 }, 20, 20, 60))
    assert.are.equal(700, XP.TurnIn({ qLevel = 20, baseXP = 0, xpNow = 700 }, 40, 20, 60))
    assert.are.equal(300, XP.TurnIn({ xpNow = 300 }, 30, 20, 60))
  end)
end)

describe("FR-033 XP table", function()
  it("scales the Classic table by the game's value at the current level", function()
    local env, ns = M.session()
    env.UnitLevel = function() return 10 end
    env.UnitXPMax = function() return ns.XP_TABLE[10] * 1.5 end
    assert.are.equal(13200, ns.Geo.XPNeeded(11))
    assert.is_nil(ns.Geo.XPNeeded(60))
  end)
  it("carries the XP beyond a level over to the next", function()
    local s = XP.LevelUp({ level = 10, xp = 0, need = 500 }, 600, { [11] = 1000 }, 60)
    assert.are.same({ 11, 100 }, { s.level, s.xp })
  end)
  it("levels up no further than the table", function()
    assert.are.equal(11, XP.LevelUp({ level = 11, xp = 0 }, 1e9, {}, 60).level)
  end)
end)

describe("FR-034 XP at the level reached [004 FR-023]", function()
  it("computes each step's XP at the level reached before it", function()
    local res = evaluate({ player = { level = 10, xpMax = 90 }, quests = { [1] = M.quest({ inLog = true }) },
      steps = { kill(1, 10), kill(1, 10, 10) } })
    assert.are.same({ 11, 95, 85 }, { res.level[2], res.xp[2], res.xp[3] })
  end)
  it("adds the rested bonus to an objective's XP, for the levels and the totals (004 FR-023)", function()
    local res = evaluate({ player = { level = 10, xpMax = 100, rested = 50 },
      quests = { [1] = M.quest({ inLog = true }) }, steps = { kill(1, 10) } })
    assert.are.same({ 145, 145, 11 }, { res.xp[2], res.xpTotal, res.level[2] })
  end)
  it("sums a dungeon visit's members, the rested bonus on its monsters only", function()
    local inside = M.pt(0)
    inside.instance = 9
    local res = evaluate({ player = { level = 10, xpMax = 100000, rested = 1000 },
      quests = { [1] = M.quest({ inLog = true, qLevel = 10, baseXP = 300 }) },
      steps = { M.step("obj", 1, 0, { points = { inside }, objective = { kind = "kill", count = 2,
        monsters = { { level = 10, rank = 0, n = 5, spawns = { inside } } } } }),
        M.step("turnin", 1, 0, { points = { inside } }) } })
    assert.are.same({ 680, 300, 380 }, { res.xp[2], res.questXP, res.mobXP })
  end)
end)
