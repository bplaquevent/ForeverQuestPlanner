-- Roadbook computation, time on the spot (spec 003: FR-027 to FR-030).
local M = dofile("tests/computation/support.lua")
local pt = M.pt
local RS = M.solver()
local Objectives, Spots = RS.Objectives, RS.Spots

-- Time on the spot of a step at its first point, arriving from x = 0 (Objectives.OnSpot).
local function onSpot(P, st, c)
  return Objectives.OnSpot(P, st, c or { p = st.points and st.points[1] or pt(0) }, pt(0))
end

local function objective(kind, count, extra)
  local o = { kind = kind, count = count }
  for k, v in pairs(extra or {}) do o[k] = v end
  return M.step("obj", 1, 50, { objective = o })
end

describe("FR-027 fixed times", function()
  it("gives 10 s to a pick-up, a turn-in and a flight master", function()
    local P = M.problem(RS)
    assert.are.same({ 10, 10, 10 }, { onSpot(P, M.step("take", 1, 0)), onSpot(P, M.step("turnin", 1, 100)),
      onSpot(P, { kind = "fm", points = { pt(0) } }) })
    local _, gns = M.gameData()
    assert.are.equal(10, gns.Geo.FlightMasterStep({ id = 1, name = "FM", p = { c = 0, x = 0, y = 0, area = 12 } }).work)
  end)
  it("gives 60 min to a dungeon visit and 60 s to a service", function()
    local P = M.problem(RS)
    assert.are.same({ 3600, 60 }, { onSpot(P, { kind = "dungeon", points = { pt(0) } }),
      onSpot(P, { kind = "service", points = { pt(0) } }) })
    local _, ns = M.session()
    ns.Settings().service = { kind = "vendor", name = "V", p = pt(10) }
    ns.Geo.ServicePending = function() return ns.Settings().service end
    assert.are.equal(60, ns.Geo.ServiceStep().work)
  end)
end)

describe("FR-028 time per objective", function()
  it("weighs the hunting time by the spot's density", function()
    assert.are.same({ 0.75, 1, 1, 1.25, 1.25, 1.6 }, { Spots.Factor({ n = 15 }), Spots.Factor({ n = 14 }),
      Spots.Factor({ n = 8 }), Spots.Factor({ n = 7 }), Spots.Factor({ n = 4 }), Spots.Factor({ n = 3 }) })
    assert.near(0.975, Spots.Factor({ n = 20 }, 21), 1e-9)
  end)
  it("gives each kind of objective its time per unit", function()
    local k = M.constants()
    local function per(kind, monsters) return (Objectives.PerUnit({ kind = kind, monsters = monsters }, k)) end
    local mob = { { level = 30, rank = 0, n = 5 } }
    local elite = { { level = 30, rank = 1, n = 5 } }
    local function rated(rate) return { { level = 30, rank = 0, n = 5, rate = rate } } end
    assert.are.same({ 30, 75, 75, 60, 60, 3000, 20, 10, 10, 10 }, { per("kill", mob), per("kill", elite),
      per("loot", rated(40)), per("loot", mob), per("loot", rated(0)), per("loot", rated(0.5)), per("use"),
      per("talk"), per("buy"), per("place") })
  end)
  it("takes 225 s for 10 monsters and 281.25 s for 5 items at 40 % in a dense spot (US3)", function()
    local P = M.problem(RS)
    local spot = { p = pt(50), n = 20 }
    local monsters = { { level = 30, rank = 0, n = 20, rate = 40 } }
    assert.near(225, onSpot(P, objective("kill", 10, { monsters = monsters }), { p = pt(50), spot = spot }), 1e-9)
    assert.near(281.25, onSpot(P, objective("loot", 5, { monsters = monsters }), { p = pt(50), spot = spot }), 1e-9)
  end)
end)

describe("FR-029 escort time [004 FR-013][004 FR-021]", function()
  it("adds the NPC's slower walk on the walk's length and 90 s", function()
    local P = M.problem(RS)
    local st = M.step("obj", 1, 1000, { escort = true, objective = { kind = "place", count = 1 } })
    local d = 1000 * M.constants().PATH_FACTOR
    assert.near(d / 2.5 - d / 7 + 90, onSpot(P, st), 1e-9)
    assert.near(90, Objectives.OnSpot(P, st, { p = pt(1000, 0, 1) }, pt(0)), 1e-9)
  end)
  it("ends at the turn-in when it has no objective", function()
    local P = M.problem(RS)
    local d = 500 * M.constants().PATH_FACTOR
    assert.near(10 + d / 2.5 - d / 7 + 90, onSpot(P, M.step("turnin", 1, 500, { escort = true })), 1e-9)
  end)
  it("is glued to its pick-ups only when it starts at them", function()
    local _, ns = M.session()
    local Geo = ns.Geo
    Geo.IsEscort = function() return true end
    Geo.StartPlaces = function() return nil end
    local tg = { kind = "explore", points = { pt(1000) }, ref = "explore" }
    local task = { id = 1, kind = "take", targets = { tg, start = { pt(0) }, finish = { pt(100) } },
      remaining = { { tg = tg, count = 1 } } }
    local steps = Geo.QuestFacts(task, pt(0))
    assert.is_true(steps[2].escort and steps[2].glue)
    task.kind = "do"
    steps = Geo.QuestFacts(task, pt(0))
    assert.is_true(steps[1].escort)
    assert.is_nil(steps[1].glue)
  end)
end)

describe("FR-030 raising a profession", function()
  it("takes 20 s per missing point, 20 s at least", function()
    local P = M.problem(RS)
    assert.are.equal(600, onSpot(P, M.step("skill", 1, 0, { need = 50, have = 20 })))
    assert.are.equal(20, onSpot(P, M.step("skill", 1, 0, { need = 20, have = 20 })))
  end)
end)
