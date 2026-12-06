-- Time on the spot and XP of a step for the new solver (specs/004-solver-rewrite: US4; spec 003 FR-027
-- to FR-030).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local World, Network, Objectives = RS.World, RS.Network, RS.Objectives
local pt = M.pt

-- A prepared problem on the world of these fields, with its network (no flight point) and the facts'
-- settings.
local function problem(fields, quests)
  local facts = M.facts({ world = fields or {}, quests = quests or {} })
  local W = World.Build(facts.world, facts.settings)
  return { W = W, k = facts.settings, speed = 7, quests = facts.quests, player = facts.player },
    Network.Build(W, {}, 7)
end

local function monster(level, rank, rate, n)
  return { level = level, rank = rank, rate = rate, n = n, spawns = {} }
end

local function obj(kind, count, monsters, extra)
  local s = { kind = "obj", points = { pt(0) }, objective = { kind = kind, count = count, monsters = monsters } }
  for key, v in pairs(extra or {}) do s[key] = v end
  return s
end

describe("Objectives.Set", function()
  it("takes the monsters with a rate and a spawn, else with a spawn, else all alike", function()
    local a, b, c = monster(20, 0, 50, 30), monster(22, 0, nil, 10), monster(25, 0, 10, 0)
    assert.are.same({ { m = a, w = 30 } }, Objectives.Set({ monsters = { a, b, c } }))
    assert.are.same({ { m = b, w = 10 } }, Objectives.Set({ monsters = { b, c } }))
    assert.are.same({ { m = c, w = 1 } }, Objectives.Set({ monsters = { c } }))
    assert.are.same({}, Objectives.Set({}))
  end)
end)

describe("Objectives.Monsters", function()
  it("averages the levels known, without a level when none is", function()
    local k = M.facts().settings
    local f = Objectives.Monsters({ monsters = { monster(nil, 1, nil, 5) } }, k)
    assert.are.same({ nil, 1 }, { f.level, f.elite })
    assert.is_nil(f.rate)
    assert.are.same({ 0 }, { Objectives.Monsters({}, k).elite })
  end)
end)

describe("FR-016 one set of monsters for level, rank and rate", function()
  it("weights the level, the elite share and the rate by the same spawns", function()
    local o = { kind = "loot", count = 1, monsters = { monster(20, 0, 50, 30), monster(22, 1, 20, 10) } }
    local f = Objectives.Monsters(o, M.facts().settings)
    assert.are.equal(21, f.level)
    assert.near(0.25, f.elite, 1e-9)
    assert.near(42.5, f.rate, 1e-9)
  end)
  it("gives the XP of those monsters", function()
    local P = problem()
    local s = obj("kill", 4, { monster(30, 0, nil, 30), monster(30, 1, nil, 10) })
    assert.are.equal(math.floor(4 * (195 * 30 + 390 * 10) / 40), Objectives.XP(P, s, 30))
  end)
end)

describe("Objectives.PerUnit", function()
  local k = M.facts().settings
  it("times a monster, a loot by its drop rate, else the setting", function()
    assert.are.same({ 30, 1 }, { Objectives.PerUnit({ kind = "kill", monsters = { monster(20, 0, nil, 5) } }, k) })
    assert.are.same({ 60, 2 }, { Objectives.PerUnit({ kind = "loot", monsters = { monster(20, 0, 50, 5) } }, k) })
    assert.are.same({ 60, 2 }, { Objectives.PerUnit({ kind = "loot", monsters = { monster(20, 0, nil, 5) } }, k) })
    assert.are.same({ 3000, 100 }, { Objectives.PerUnit({ kind = "loot", monsters = { monster(20, 0, 0.5, 5) } }, k) })
  end)
  it("takes 20 s to use an object, 10 s otherwise", function()
    assert.are.same({ 20, 0 }, { Objectives.PerUnit({ kind = "use" }, k) })
    assert.are.same({ 10, 10, 10 }, { Objectives.PerUnit({ kind = "talk" }, k),
      Objectives.PerUnit({ kind = "place" }, k),
      (Objectives.PerUnit({ kind = "buy" }, k)) })
  end)
end)

describe("FR-019 an elite of unknown level timed as an elite", function()
  it("takes the elite time and gives no XP", function()
    local s = obj("kill", 2, { monster(nil, 1, nil, 5) })
    assert.are.same({ 75, 1 }, { Objectives.PerUnit(s.objective, M.facts().settings) })
    assert.are.equal(0, Objectives.XP(problem(), s, 30))
  end)
end)

describe("Objectives.Escort", function()
  it("walks with the NPC, 90 s more, nothing faster than it", function()
    local W = problem().W
    assert.near(700 * 1.35 / 2.5 - 700 * 1.35 / 7 + 90, Objectives.Escort(W, pt(0), pt(700), 7), 1e-9)
    assert.are.equal(90, Objectives.Escort(W, pt(0), pt(700), 2))
    assert.are.equal(90, Objectives.Escort(W, pt(0), pt(0, 0, 2), 7))
  end)
end)

describe("FR-013 escort walks the travel model", function()
  it("takes the walk's length through the passes", function()
    local y = math.sqrt(200 * 200 - 150 * 150)
    local W = problem({ zoneAt = function(p) return p.x <= 150 and 1 or 2 end,
      passes = { { c = 1, x = 150, y = y, a = 1, b = 2 } } }).W
    assert.near(480 / 2.5 - 480 / 7 + 90, Objectives.Escort(W, pt(0), pt(300), 7), 1e-9)
    assert.near(213.429, Objectives.Escort(W, pt(0), pt(300), 7), 1e-3)
  end)
end)

describe("Objectives.OnSpot", function()
  local P = problem()
  local c = { p = pt(0) }
  it("gives the fixed times", function()
    assert.are.same({ 10, 10, 10, 20, 3600, 60 }, { Objectives.OnSpot(P, { kind = "take" }, c),
      Objectives.OnSpot(P, { kind = "turnin" }, c), Objectives.OnSpot(P, { kind = "fm" }, c),
      Objectives.OnSpot(P, { kind = "bind" }, c), Objectives.OnSpot(P, { kind = "dungeon" }, c),
      Objectives.OnSpot(P, { kind = "service" }, c) })
  end)
  it("raises a profession point by point, one at least", function()
    assert.are.equal(30 * 20, Objectives.OnSpot(P, { kind = "skill", need = 150, have = 120 }, c))
    assert.are.equal(20, Objectives.OnSpot(P, { kind = "skill", need = 150, have = 150 }, c))
  end)
  it("counts the objective's units, × the spot's factor at a spot", function()
    local s = obj("kill", 10, { monster(20, 0, nil, 20) })
    assert.are.equal(300, Objectives.OnSpot(P, s, c))
    assert.are.equal(300 * 0.75, Objectives.OnSpot(P, s, { p = pt(0), spot = { n = 15 } }))
    assert.are.equal(20, Objectives.OnSpot(P, obj("use", 1), { p = pt(0), spot = { n = 3 } }))
  end)
  it("times an escort by its walk with the NPC, on its turn-in added to the 10 s", function()
    local e = obj("place", 1, nil, { escort = true })
    assert.near(Objectives.Escort(P.W, pt(0), pt(700), 7), Objectives.OnSpot(P, e, { p = pt(700) }, pt(0)), 1e-9)
    local t = { kind = "turnin", escort = true }
    assert.near(10 + Objectives.Escort(P.W, pt(0), pt(700), 7), Objectives.OnSpot(P, t, { p = pt(700) }, pt(0)), 1e-9)
  end)
end)

describe("FR-021 escort with several places", function()
  it("times the escort from the last place as from a single one", function()
    local P = problem()
    local e = obj("place", 1, nil, { escort = true, glue = true })
    local fromLast = pt(200)
    assert.near(Objectives.Escort(P.W, fromLast, pt(900), 7), Objectives.OnSpot(P, e, { p = pt(900) }, fromLast), 1e-9)
  end)
end)

describe("Objectives.Choose", function()
  it("takes the place of least travel and time on the spot, the first on a tie", function()
    local P, net = problem()
    local s = { kind = "turnin", points = { pt(300), pt(100), pt(-100) } }
    local c, travel, onSpot = Objectives.Choose(P, net, 30, pt(0), s)
    assert.are.equal(100, c.p.x)
    assert.near(100 * 1.35 / 7, travel, 1e-9)
    assert.are.equal(10, onSpot)
    local first = Objectives.Choose(P, net, 30, nil, { kind = "take", points = { pt(5), pt(6) } })
    assert.are.equal(5, first.p.x)
  end)
end)

describe("FR-014 point chosen by travel time", function()
  it("prefers a farther spot whose hunting is quicker", function()
    local P, net = problem()
    local spawns = {}
    for i = 0, 2 do spawns[#spawns + 1] = pt(100 + i * 10) end
    for i = 0, 14 do spawns[#spawns + 1] = pt(400 + i * 5) end
    local s = obj("kill", 10, { { level = 20, rank = 0, n = 18, spawns = spawns } })
    local c = Objectives.Choose(P, net, 30, pt(0), s)
    assert.are.equal(15, c.spot.n)
  end)
end)

describe("Objectives.XP", function()
  it("gives a turn-in its quest XP, nothing to the other steps or at the maximum level", function()
    local P = problem(nil, { [1] = { qLevel = 30, baseXP = 1000 } })
    assert.are.equal(1000, Objectives.XP(P, { kind = "turnin", quest = 1 }, 30))
    assert.are.equal(0, Objectives.XP(P, { kind = "take", quest = 1 }, 30))
    assert.are.equal(0, Objectives.XP(P, obj("talk", 1), 30))
    assert.are.equal(0, Objectives.XP(P, obj("kill", 1, { monster(60, 0, nil, 5) }), 60))
    assert.are.equal(0, Objectives.XP(P, obj("kill", 1, {}), 30))
  end)
end)
