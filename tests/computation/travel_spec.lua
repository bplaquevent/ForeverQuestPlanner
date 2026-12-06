-- Roadbook computation, travel (spec 003: FR-020 to FR-026).
local M = dofile("tests/computation/support.lua")
local pt = M.pt
local RS = M.solver()
local Walk, Network = RS.Walk, RS.Network

-- The prepared problem (and its world W) of these world fields.
local function world(fields, extra)
  local e = { world = fields or {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  local P = M.problem(RS, e)
  return P.W, P
end

-- The travel of each step of a route of pick-ups at xs (quests 1, 2…), as Simulate.Evaluate gives it.
local function travel(fields, extra, xs)
  local e = { world = fields or {}, quests = {}, steps = {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  for i, x in ipairs(xs) do
    e.quests[i] = M.quest({ inLog = true })
    e.steps[i] = M.step("turnin", i, x)
  end
  local P = M.problem(RS, e)
  local r = { P.start }
  for _, st in ipairs(P.placed) do r[#r + 1] = st end
  return RS.Simulate.Evaluate(P, r, M.ctx(RS)).travel
end

describe("FR-020 walk length", function()
  it("is the straight distance × 1.35 at 7 yd/s, none to another continent", function()
    local W = world()
    assert.near(135, Walk.Cost(W, pt(0), pt(700), 7, 30), 1e-9)
    assert.are.equal(math.huge, Walk.Cost(W, pt(0), pt(700, 0, 1), 7, 30))
  end)
  it("goes through the passes × 1.2 between zones, straight under 200 yd", function()
    local zoneAt = function(p) return p.x < 500 and 1 or 2 end
    local W = world({ zoneAt = zoneAt, passes = { { c = 0, x = 500, y = 300, a = 1, b = 2 } } })
    assert.near(2 * math.sqrt(340000) * 1.2 / 7, Walk.Cost(W, pt(0), pt(1000), 7, 30), 1e-9)
    assert.near(199.918, Walk.Cost(W, pt(0), pt(1000), 7, 30), 1e-3)
    assert.near(190 * 1.35 / 7, Walk.Cost(W, pt(400), pt(590), 7, 30), 1e-9)
    local zone3 = function(p) return (p.x < 500 and 1) or (p.x < 1000 and 2) or 3 end
    local W3 = world({ zoneAt = zone3, passes = { { c = 0, x = 500, y = 0, a = 1, b = 2 },
      { c = 0, x = 1000, y = 0, a = 2, b = 3 } } })
    local d, way = Walk.Way(W3, pt(0), pt(1500))
    assert.are.equal(1500, d)
    assert.are.equal(2, #way)
    assert.near(1500 * 1.2 / 7, Walk.Cost(W3, pt(0), pt(1500), 7, 30), 1e-9)
  end)
end)

describe("FR-021 speed [OQ-023]", function()
  it("is the running speed, or the mount speed learned", function()
    local env, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    assert.are.equal(7, ns.TravelSpeed())
    env.IsMounted = function() return true end
    env.GetUnitSpeed = function() return 0, 9.8 end
    ns.Geo.LearnMountSpeed()
    assert.are.equal(9.8, ns.TravelSpeed())
    env.GetUnitSpeed = function() return 0, 5 end
    ns.Geo.LearnMountSpeed()
    assert.are.equal(9.8, ns.TravelSpeed())
  end)
  it("divides every walk", function()
    local t = travel({}, { player = { speed = 10 } }, { 700, 1000 })
    assert.near(700 * 1.35 / 10, t[2], 1e-9)
    assert.near(300 * 1.35 / 10, t[3], 1e-9)
  end)
end)

describe("FR-022 danger [004 FR-011][004 FR-012]", function()
  local zones = { [1] = { min = 30 }, [2] = { min = 33 } }
  it("makes a piece 1.5 times as long through a zone above the level + 2", function()
    local W = world({ zones = zones, zoneAt = function(p) return p.x >= 600 and 2 or 1 end })
    assert.near(202.5, Walk.Cost(W, pt(0), pt(700), 7, 30), 1e-9)
    assert.near(135, Walk.Cost(W, pt(0), pt(700), 7, 31), 1e-9)
  end)
  it("checks every piece, short or long, at its start and every quarter (004 FR-011)", function()
    local hot = { [1] = { min = 30 }, [2] = { min = 40 } }
    local W = world({ zones = hot, zoneAt = function(p) return p.x >= 200 and 2 or 1 end })
    assert.near(300 * 1.35 * 1.5 / 7, Walk.Cost(W, pt(0), pt(300), 7, 30), 1e-9)
    local W2 = world({ zones = hot, zoneAt = function(p) return p.x < 100 and 2 or 1 end })
    assert.near(202.5, Walk.Cost(W2, pt(0), pt(700), 7, 30), 1e-9)
  end)
end)

describe("FR-023 network", function()
  local function nodes(middleKnown)
    return { nodes = { { id = 1, p = pt(0), known = true }, { id = 2, p = pt(3000), known = true },
      { id = 3, p = pt(1500), known = middleKnown } } }
  end
  it("flies between known flight points: length / 30 + 30", function()
    local f = nodes(true)
    f.edges = { { 1, 2, 3000 } }
    local W, P = world(f)
    assert.near(130, Network.Route(W, pt(0), pt(3000), P.net0, 30), 1e-9)
    assert.near(157, Network.Route(W, pt(-70), pt(3070), P.net0, 30), 1e-9)
  end)
  it("flies over known flight points only", function()
    local f = nodes(false)
    f.edges = { { 1, 3, 1500 }, { 3, 2, 1500 } }
    local W, P = world(f)
    assert.near(578.571, Network.Route(W, pt(0), pt(3000), P.net0, 30), 1e-3)
  end)
  it("takes a line in 180 s, one way", function()
    local W, P = world({ docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(20000) } },
      links = { { 1, 2, "boat" } } })
    assert.near(180, Network.Route(W, pt(0), pt(20000), P.net0, 30), 1e-9)
    assert.near(3857.143, Network.Route(W, pt(20000), pt(0), P.net0, 30), 1e-3)
  end)
  it("keeps the lines of the character's faction, docks within 60 yd merged", function()
    local env, ns = M.session()
    env.UnitFactionGroup = function() return "Horde" end
    local function line(route, kind, x1, x2, faction)
      return { route = route, kind = kind, from = pt(x1), to = pt(x2), faction = faction }
    end
    ns.OM.Transports = function()
      return { line("z", "zeppelin", 0, 5000), line("a", "airship", 50, 9000), line("b", "boat", 0, 5040, "Horde"),
        line("p", "boat", 100, 15000) }
    end
    ns.OM.FlightNodes = function() return {} end
    ns.Geo.docks, ns.Geo.transports = nil, nil
    local dk = ns.Geo.Docks()
    assert.are.equal(3, #dk.docks)
    local modes = {}
    for _, l in ipairs(dk.links) do modes[#modes + 1] = l[3] end
    assert.are.same({ "zeppelin", "airship", "boat" }, modes)
  end)
  it("uses a flight point of the character's faction and class", function()
    local faction = "A"
    local _, ns = M.gameData({ ["QuestAnalysis.lua"] = function(n)
      n.PlayerFaction = function() return faction end
    end })
    ns.OM.FlightNodes = function()
      return { [1] = { faction = 1 }, [2] = { faction = 2 }, [3] = { faction = 3, class = "DRUID" },
        [4] = { faction = 3, class = "SHAMAN" } }
    end
    local Geo = ns.Geo
    assert.are.same({ true, false, false, true },
      { Geo.NodeUsable(1), Geo.NodeUsable(2), Geo.NodeUsable(3), Geo.NodeUsable(4) })
    faction = nil
    assert.is_false(Geo.NodeUsable(1))
  end)
end)

describe("FR-024 hunting spots [OQ-016]", function()
  local function spawns(list)
    local out = {}
    for i, xy in ipairs(list) do out[i] = pt(xy[1] * 10, xy[2] * 10) end
    return out
  end
  it("groups the spawns within 100 yd, 3 at least, 400 read at most", function()
    local spots = RS.Spots.Build({ { spawns = spawns({ { 10, 10 }, { 12, 10 }, { 10, 12 }, { 12, 12 }, { 50, 50 },
      { 51, 50 }, { 50, 51 }, { 90, 90 } }) } })
    assert.are.equal(2, #spots)
    assert.are.same({ 4, 100, 100 }, { spots[1].n, spots[1].p.x, spots[1].p.y })
    assert.are.same({ 3, 500, 500 }, { spots[2].n, spots[2].p.x, spots[2].p.y })
    local _, ns, _, fake = M.gameData()
    local many = {}
    for i = 1, 450 do many[i] = { i % 90, 10 } end
    fake.npc[2] = { spawns = { [12] = many } }
    assert.are.equal(400, #ns.Geo.AllSpawns(2))
  end)
  it("chooses the spot of least travel and hunting time", function()
    local monsters = { { level = 30, rank = 0, n = 23, spawns = spawns({ { 7, 0 }, { 7.2, 0 }, { 7.4, 0 },
      { 70, 0 }, { 70, 1 }, { 70, 2 }, { 70, 3 }, { 70, 4 }, { 70, 5 }, { 70, 6 }, { 70, 7 }, { 70, 8 },
      { 70, 9 }, { 70, -1 }, { 70, -2 }, { 70, -3 }, { 70, -4 }, { 70, -5 }, { 70, -6 }, { 70, -7 }, { 70, -8 },
      { 70, -9 }, { 71, 0 } }) } }
    local P = M.problem(RS, { quests = { [1] = M.quest({ inLog = true }) },
      steps = { M.step("obj", 1, 70, { objective = { kind = "kill", count = 10, monsters = monsters } }) } })
    local c = RS.Objectives.Choose(P, P.net0, 30, pt(0), P.placed[1])
    assert.are.same({ 2, 20, 700 }, { #P.placed[1].cands, c.spot.n, c.p.x })
  end)
  it("offers the solver the 8 densest spots, none for an escort", function()
    local list = {}
    for i = 1, 10 do
      for j = 0, 2 do list[#list + 1] = { i * 100, j } end
    end
    local o = { kind = "kill", count = 2, monsters = { { level = 30, rank = 0, n = 30, spawns = spawns(list) } } }
    assert.are.equal(8, #RS.Spots.Candidates({ kind = "obj", objective = o }))
    assert.are.equal(1, #RS.Spots.Candidates({ kind = "obj", objective = o, escort = true, points = { pt(0) } }))
  end)
  it("makes one place per spot", function()
    local o = { kind = "kill", count = 2, monsters = { { level = 30, rank = 0, n = 6,
      spawns = spawns({ { 2, 0 }, { 2, 1 }, { 2, 2 }, { 50, 0 }, { 50, 1 }, { 50, 2 } }) } } }
    assert.are.equal(2, #RS.Spots.Candidates({ kind = "obj", objective = o }))
  end)
end)

describe("FR-025 a leg", function()
  it("starts from one of the 3 network points nearest", function()
    local docks = {}
    for i, x in ipairs({ -100, -110, -120, 130, 20130 }) do docks[i] = { name = "d" .. i, p = pt(x) } end
    local W, P = world({ docks = docks, links = { { 4, 5, "boat" } } })
    assert.near(330 * 1.35 / 7 + 180, Network.Route(W, pt(0), pt(20130), P.net0, 30), 1e-9)
  end)
  it("costs 480 s with no way, 0 without a point (Network.Route only)", function()
    local W, P = world()
    assert.are.equal(480, Network.Route(W, pt(0), pt(0, 0, 1), P.net0, 30))
    assert.are.equal(0, Network.Route(W, nil, pt(0), P.net0, 30))
    assert.are.equal(0, Network.Route(W, pt(0), nil, P.net0, 30))
  end)
end)

describe("FR-026 skipped transport banned once", function()
  local flights = { nodes = { { id = 1, p = pt(0), known = true }, { id = 2, p = pt(3000), known = true } },
    edges = { { 1, 2, 3000 }, { 2, 1, 3000 } } }
  it("bans the flights from within 200 yd on the first leg only", function()
    local t = travel(flights, { ban = { mode = "flight", from = pt(150) } }, { 3000, 0, 3000 })
    assert.near(578.571, t[2], 1e-3)
    assert.near(130, t[3], 1e-9)
    assert.near(130, t[4], 1e-9)
    assert.near(130, travel(flights, { ban = { mode = "flight", from = pt(250) } }, { 3000 })[2], 1e-9)
  end)
  it("bans the line whose two docks are within 200 yd", function()
    local boat = { docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(20000) } }, links = { { 1, 2, "boat" } } }
    assert.near(3857.143, travel(boat, { ban = { mode = "boat", from = pt(150), to = pt(20150) } }, { 20000 })[2], 1e-3)
    assert.near(180, travel(boat, { ban = { mode = "boat", from = pt(150), to = pt(20250) } }, { 20000 })[2], 1e-9)
  end)
  it("is asked when the player skips a transport", function()
    local t = M.follow()
    local destP = pt(3000)
    local s = M.gameStep("travel", nil, 100, { task = { mode = "flight", destP = destP } })
    M.freeze(t.Geo, s)
    local got
    t.CP.CurrentFocus = function() return nil end
    t.CP.Replan = function(_, opts)
      got = opts.ban
      return true
    end
    t.CP.SkipStep(s)
    assert.are.same({ "flight", s.p, destP }, { got.mode, got.from, got.to })
  end)
end)
