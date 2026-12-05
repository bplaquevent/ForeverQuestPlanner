-- Roadbook computation, time on the spot (spec 003: FR-027 to FR-030).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

-- A session building the steps of a quest (MakeStops), the places, spots and escorts stubbed.
local function steps()
  local _, ns, log = M.session()
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  local Geo = ns.Geo
  Geo.StartPlaces = function() return nil end
  Geo.BestSpot = function() return nil end
  Geo.IsEscort = function() return false end
  Geo.NearestSkillTrainer = function() return nil end
  return ns, Geo
end

local function task(kind, remaining, extra)
  local t = { id = 1, kind = kind, xp = 0, remaining = remaining or {},
    targets = { start = { pt(0) }, finish = { pt(100) } } }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function target(kind, x, extra)
  local tg = { kind = kind, points = { pt(x) } }
  for k, v in pairs(extra or {}) do tg[k] = v end
  return tg
end

describe("FR-027 fixed times", function()
  it("gives 10 s to a pick-up, a turn-in and a flight master", function()
    local ns = steps()
    local stops = ns.MakeStops(task("take"), pt(0), 30)
    assert.are.same({ 10, 10 }, { stops[1].work, stops[2].work })
    local _, gns = M.gameData()
    assert.are.equal(10, gns.Geo.FlightMasterStep({ id = 1, name = "FM", p = { c = 0, x = 0, y = 0, area = 12 } }).work)
  end)
  it("gives 60 min to a dungeon visit and 60 s to a service", function()
    local ns, Geo = steps()
    local inside = { kind = "obj", p = { c = 0, x = 100, y = 0, instance = "G" } }
    local A = { id = 1, pres = {}, stops = { { kind = "take", p = pt(0) }, inside, { kind = "turnin", p = pt(200) } } }
    for _, st in ipairs(A.stops) do st.task = A end
    local visits = Geo.GroupDungeons({ A })
    assert.are.equal(3600, visits[1].work)
    ns.Settings().service = { kind = "vendor", name = "V", p = pt(10) }
    Geo.ServicePending = function() return ns.Settings().service end
    assert.are.equal(60, Geo.ServiceStep().work)
  end)
end)

describe("FR-028 time per objective", function()
  it("weighs the hunting time by the spot's density", function()
    local _, Geo = steps()
    assert.are.same({ 0.75, 1, 1, 1.25, 1.25, 1.6 }, { Geo.SpotFactor({ n = 15 }), Geo.SpotFactor({ n = 14 }),
      Geo.SpotFactor({ n = 8 }), Geo.SpotFactor({ n = 7 }), Geo.SpotFactor({ n = 4 }), Geo.SpotFactor({ n = 3 }) })
    assert.near(0.975, Geo.SpotFactor({ n = 20 }, 21), 1e-9)
  end)
  it("gives each kind of objective its time per unit", function()
    local ns = steps()
    local U = ns.UnitTime
    assert.are.same({ 30, 75, 75, 60, 60, 3000, 20, 10, 10, 10 }, { U({ kind = "kill" }),
      U({ kind = "kill", elite = true }), U({ kind = "item", rate = 40 }), U({ kind = "item" }),
      U({ kind = "item", rate = 0 }), U({ kind = "item", rate = 0.5 }), U({ kind = "object" }), U({ kind = "talk" }),
      U({ kind = "buy" }), U({ kind = "explore" }) })
  end)
  it("takes 225 s for 10 monsters and 281.25 s for 5 items at 40 % in a dense spot (US3)", function()
    local ns, Geo = steps()
    local spot = { p = pt(50), n = 20 }
    Geo.BestSpot = function(r) return spot, 1, r.tg.kind == "item" and r.count * 2.5 or r.count end
    local kill = ns.MakeStops(task("do", { { tg = target("kill", 50, { mobIds = { 1 } }), count = 10 } }), pt(0), 30)
    assert.near(225, kill[1].work, 1e-9)
    local item = ns.MakeStops(task("do", { { tg = target("item", 50, { mobIds = { 1 }, rate = 40 }), count = 5 } }),
      pt(0), 30)
    assert.near(281.25, item[1].work, 1e-9)
  end)
end)

describe("FR-029 escort time [KD-003][OQ-021]", function()
  local function escort()
    local ns, Geo = steps()
    Geo.IsEscort = function() return true end
    return ns, Geo
  end
  it("adds the NPC's slower walk on the straight distance and 90 s, glued to the pick-up", function()
    local ns = escort()
    local stops = ns.MakeStops(task("take", { { tg = target("explore", 1000), count = 1 } }), pt(0), 30)
    assert.near(1000 / 2.5 - 1000 / 7 + 90, stops[2].work, 1e-9)
    assert.near(347.143, stops[2].work, 1e-3)
    assert.is_true(stops[2].escort)
    assert.is_true(stops[2].glue)
    local other = ns.MakeStops(task("take", { { tg = { kind = "explore", points = { pt(1000, 0, 1) } }, count = 1 } }),
      pt(0), 30)
    assert.near(90, other[2].work, 1e-9)
  end)
  it("ends at the turn-in when it has no objective", function()
    local ns = escort()
    local stops = ns.MakeStops(task("take", {}, { targets = { start = { pt(0) }, finish = { pt(500) } } }), pt(0), 30)
    assert.is_true(stops[2].escort)
    assert.is_true(stops[2].glue)
    assert.near(10 + 200 - 500 / 7 + 90, stops[2].work, 1e-9)
  end)
  it("is not glued once picked up, nor after several pick-up places", function()
    local ns, Geo = escort()
    local stops = ns.MakeStops(task("do", { { tg = target("explore", 1000), count = 1 } }), pt(0), 30)
    assert.is_nil(stops[1].glue)
    Geo.StartPlaces = function() return { pt(0), pt(300) } end
    stops = ns.MakeStops(task("take", {}), pt(0), 30)
    assert.is_nil(stops[3].escort)
    assert.are.equal(10, stops[3].work)
  end)
end)

describe("FR-030 raising a profession", function()
  it("takes 20 s per missing point, 20 s at least", function()
    local ns = steps()
    local stops = ns.MakeStops(task("do", {}, { skillNeed = { skill = 1, need = 50, have = 20 } }), pt(0), 30)
    assert.are.equal("skill", stops[1].kind)
    assert.are.equal(600, stops[1].work)
    stops = ns.MakeStops(task("do", {}, { skillNeed = { skill = 1, need = 20, have = 20 } }), pt(0), 30)
    assert.are.equal(20, stops[1].work)
  end)
end)
