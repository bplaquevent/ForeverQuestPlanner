-- XP and levels of the new solver (specs/004-solver-rewrite: US5, FR-023, FR-030; spec 003 FR-031 to FR-033).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local XP = RS.XP

describe("XP.Mob", function()
  it("follows the Classic formula (spec 003 FR-031)", function()
    assert.are.equal(113, XP.Mob(30, 25, false))
    assert.are.equal(0, XP.Mob(30, 22, false))
    assert.are.equal(195, XP.Mob(30, 30, false))
    assert.are.equal(390, XP.Mob(30, 30, true))
    assert.are.equal(234, XP.Mob(30, 36, false))
    assert.are.equal(44, XP.Mob(2, 1, false))
    assert.are.equal(345, XP.Mob(60, 60, false))
    assert.are.equal(173, XP.Mob(45, 40, false))
  end)
  it("gives nothing for a monster of unknown level", function()
    assert.are.equal(0, XP.Mob(30, nil, true))
    assert.are.equal(0, XP.Mob(30, 0, false))
  end)
end)

describe("XP.Quest", function()
  it("rounds as the game does (spec 003 FR-032)", function()
    assert.are.equal(85, XP.Quest(10, 87, 10))
    assert.are.equal(430, XP.Quest(10, 434, 10))
    assert.are.equal(825, XP.Quest(10, 830, 10))
    assert.are.equal(1550, XP.Quest(10, 1530, 10))
  end)
  it("gives nothing without a level or base XP", function()
    assert.are.equal(0, XP.Quest(nil, 1000, 10))
    assert.are.equal(0, XP.Quest(10, nil, 10))
  end)
end)

describe("FR-030 Forever's quest XP fractions", function()
  it("gives 100 % up to quest level + 5, then 80, 60 and 50 %", function()
    assert.are.same({ 1000, 1000, 800, 600, 500, 500 }, { XP.Quest(20, 1000, 15), XP.Quest(20, 1000, 25),
      XP.Quest(20, 1000, 26), XP.Quest(20, 1000, 27), XP.Quest(20, 1000, 28), XP.Quest(20, 1000, 30) })
  end)
  it("gives nothing at the maximum level", function()
    assert.are.equal(0, XP.Quest(20, 1000, 60, 60))
  end)
end)

describe("XP.TurnIn", function()
  local q = { qLevel = 20, baseXP = 1000, xpNow = 1100 }
  it("scales the game's figure by the formula's change with the level", function()
    assert.are.equal(1100, XP.TurnIn(q, 20, 20, 60))
    assert.are.equal(880, XP.TurnIn(q, 26, 20, 60))
  end)
  it("takes the formula without the game's figure", function()
    assert.are.equal(800, XP.TurnIn({ qLevel = 20, baseXP = 1000 }, 26, 20, 60))
  end)
  it("keeps the game's figure when the database gives no XP, nothing at the maximum level", function()
    assert.are.equal(300, XP.TurnIn({ xpNow = 300 }, 26, 20, 60))
    assert.are.equal(0, XP.TurnIn({}, 26, 20, 60))
    assert.are.equal(0, XP.TurnIn(q, 60, 20, 60))
  end)
end)

describe("XP.Needed", function()
  it("takes the game's figure, else the table's", function()
    local t = { [30] = 1000 }
    assert.are.equal(800, XP.Needed(t, 30, 800))
    assert.are.equal(1000, XP.Needed(t, 30))
    assert.are.equal(math.huge, XP.Needed(t, 31))
  end)
end)

describe("XP.LevelUp", function()
  local t = { [30] = 1000, [31] = 2000, [59] = 5000 }
  it("goes up the levels the XP gained pays for (spec 003 FR-033)", function()
    local s = XP.LevelUp({ level = 30, xp = 900, need = 800 }, 300, t, 60)
    assert.are.same({ 31, 400, 2000 }, { s.level, s.xp, s.need })
    s = XP.LevelUp({ level = 30, xp = 0 }, 3500, t, 60)
    assert.are.same({ 32, 500 }, { s.level, s.xp })
  end)
  it("stops at the maximum level", function()
    local s = XP.LevelUp({ level = 59, xp = 0 }, 9000, t, 60)
    assert.are.same({ 60, 4000 }, { s.level, s.xp })
  end)
end)

describe("XP.Step", function()
  it("doubles monster XP while the rested bonus lasts", function()
    local s = { rested = 100 }
    local xp = XP.Step(s, "obj", 300)
    assert.are.same({ 400, 0 }, { xp, s.rested })
    assert.are.equal(300, XP.Step(s, "obj", 300))
  end)
end)

describe("FR-023 rested XP shown and counted", function()
  it("adds the rested bonus to an objective's XP, never to a quest's", function()
    local s = { level = 30, xp = 0, rested = 1000 }
    local xp, state = XP.Step(s, "obj", 600)
    assert.are.same({ 1200, 400 }, { xp, state.rested })
    xp, state = XP.Step({ rested = 1000 }, "turnin", 600)
    assert.are.same({ 600, 1000 }, { xp, state.rested })
  end)
end)

describe("XP.Reach", function()
  -- Level 30, 1000 XP to level 31; quest XP at full value (quest level 30).
  local function facts(quests)
    return M.facts({ player = { level = 30, xp = 0, xpMax = 1000 }, xpTable = { [30] = 1000, [31] = 2000 },
      quests = quests })
  end
  local function q(base, extra)
    local out = { qLevel = 30, baseXP = base, inLog = false, prereq = { all = {}, any = {} } }
    for k, v in pairs(extra or {}) do out[k] = v end
    return out
  end
  it("gives each quest the level reached by the others done first", function()
    local r = XP.Reach(facts({ [1] = q(1200), [2] = q(100, { reqLevel = 31 }) }))
    assert.are.same({ 30, 31 }, { r[1], r[2] })
    r = XP.Reach(facts({ [1] = q(500), [2] = q(100, { reqLevel = 31 }) }))
    assert.are.equal(30, r[2])
  end)
  it("leaves out the quests that follow it, and the ones given", function()
    local quests = { [1] = q(500), [2] = q(600, { prereq = { all = { 1 }, any = {} } }), [3] = q(600) }
    local r = XP.Reach(facts(quests))
    assert.are.same({ 30, 31, 31 }, { r[1], r[2], r[3] })
    r = XP.Reach(facts(quests), { [3] = true })
    assert.are.same({ 30, 30 }, { r[1], r[2] })
    assert.is_nil(r[3])
  end)
  it("needs one quest of a group of alternatives, all of a group of prerequisites", function()
    local quests = { [1] = q(500), [2] = q(500, { prereq = { all = {}, any = { 1, 9 } } }),
      [3] = q(100, { reqLevel = 31 }) }
    assert.are.equal(31, XP.Reach(facts(quests))[3])
    quests[2].prereq = { all = {}, any = { 9 } }
    assert.are.equal(30, XP.Reach(facts(quests))[3])
    quests[2].prereq = { all = { 9 }, any = {} }
    assert.are.equal(30, XP.Reach(facts(quests))[3])
  end)
  it("takes a quest in the log whatever its level", function()
    local r = XP.Reach(facts({ [1] = q(1200, { reqLevel = 40, inLog = true }), [2] = q(100, { reqLevel = 31 }) }))
    assert.are.equal(31, r[2])
  end)
end)

describe("XP.Ready", function()
  it("needs the level or the log, every prerequisite of `all`, one of `any`", function()
    local q = { reqLevel = 31, prereq = { all = { 1 }, any = { 2, 3 } } }
    assert.is_false(XP.Ready(q, 30, { [1] = true, [2] = true }))
    assert.is_true(XP.Ready(q, 31, { [1] = true, [3] = true }))
    assert.is_false(XP.Ready(q, 31, { [2] = true }))
    assert.is_false(XP.Ready(q, 31, { [1] = true }))
    assert.is_true(XP.Ready({ reqLevel = 40, inLog = true }, 30, {}))
  end)
end)

describe("XP.Followers", function()
  it("gives the quest and every quest following it, directly or not", function()
    local quests = { [1] = {}, [2] = { prereq = { all = { 1 } } }, [3] = { prereq = { any = { 2 } } }, [4] = {} }
    assert.are.same({ [1] = true, [2] = true, [3] = true }, XP.Followers(quests, 1))
    assert.are.same({ [4] = true }, XP.Followers(quests, 4))
  end)
end)

describe("XP.Climb", function()
  it("does the ready quests, the lowest required level first, and gives the level reached", function()
    local f = M.facts({ player = { level = 30, xp = 0, xpMax = 1000 }, xpTable = { [30] = 1000, [31] = 2000 },
      quests = { [1] = { qLevel = 30, baseXP = 1000, reqLevel = 31 }, [2] = { qLevel = 30, baseXP = 1000 },
        [3] = { qLevel = 30, baseXP = 1000, reqLevel = 33 } } })
    assert.are.equal(31, XP.Climb(f, { 1, 2, 3 }, {}))
    assert.are.equal(30, XP.Climb(f, { 1, 2, 3 }, { [2] = true }))
  end)
end)
