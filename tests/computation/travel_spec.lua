-- Roadbook computation, travel (spec 003: FR-020 to FR-026).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

-- A solver and its world from these world fields.
local function world(fields, extra)
  local S = M.solver()
  local e = { world = fields or {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  local P = M.problem(S, e)
  return S, S.World(P), P
end

describe("FR-020 walk length", function()
  it("is the straight distance × 1.35 at 7 yd/s, none to another continent", function()
    local S, W = world()
    assert.near(135, S.WalkCost(W, pt(0), pt(700), 7, 30), 1e-9)
    assert.are.equal(math.huge, S.WalkCost(W, pt(0), pt(700, 0, 1), 7, 30))
  end)
  it("goes through the passes × 1.2 between zones, straight under 200 yd", function()
    local zoneAt = function(p) return p.x < 500 and 1 or 2 end
    local S, W = world({ zoneAt = zoneAt, passes = { { c = 0, x = 500, y = 300, a = 1, b = 2 } } })
    assert.near(2 * math.sqrt(340000) * 1.2 / 7, S.WalkCost(W, pt(0), pt(1000), 7, 30), 1e-9)
    assert.near(199.918, S.WalkCost(W, pt(0), pt(1000), 7, 30), 1e-3)
    assert.near(190 * 1.35 / 7, S.WalkCost(W, pt(400), pt(590), 7, 30), 1e-9)
    local zone3 = function(p) return (p.x < 500 and 1) or (p.x < 1000 and 2) or 3 end
    local S3, W3 = world({ zoneAt = zone3, passes = { { c = 0, x = 500, y = 0, a = 1, b = 2 },
      { c = 0, x = 1000, y = 0, a = 2, b = 3 } } })
    local d, way = S3.WalkWay(W3, pt(0), pt(1500))
    assert.are.equal(1500, d)
    assert.are.equal(2, #way)
    assert.near(1500 * 1.2 / 7, S3.WalkCost(W3, pt(0), pt(1500), 7, 30), 1e-9)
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
    local S = M.solver()
    local P = M.problem(S, { player = { speed = 10 } })
    local res = S.Evaluate(P, { M.start(), M.step("take", 700), M.step("take", 1000) })
    assert.near(700 * 1.35 / 10, res.travel[2], 1e-9)
    assert.near(300 * 1.35 / 10, res.travel[3], 1e-9)
  end)
end)

describe("FR-022 danger [KD-001][OQ-001]", function()
  local zones = { [1] = { min = 30 }, [2] = { min = 33 } }
  it("makes the whole walk 1.5 times as long through a zone above the level + 2", function()
    local S, W = world({ zones = zones, zoneAt = function(p) return p.x >= 600 and 2 or 1 end })
    assert.near(202.5, S.WalkCost(W, pt(0), pt(700), 7, 30), 1e-9)
    assert.near(135, S.WalkCost(W, pt(0), pt(700), 7, 31), 1e-9)
  end)
  it("does not check a piece of 300 yd or less, nor its start (KD-001)", function()
    local S, W = world({ zones = { [1] = { min = 30 }, [2] = { min = 40 } },
      zoneAt = function(p) return p.x >= 200 and 2 or 1 end })
    assert.near(300 * 1.35 / 7, S.WalkCost(W, pt(0), pt(300), 7, 30), 1e-9)
    local S2, W2 = world({ zones = { [1] = { min = 30 }, [2] = { min = 40 } },
      zoneAt = function(p) return p.x < 100 and 2 or 1 end })
    assert.near(135, S2.WalkCost(W2, pt(0), pt(700), 7, 30), 1e-9)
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
    local S, W, P = world(f)
    assert.near(130, S.Route(W, pt(0), pt(3000), P.net0, 30), 1e-9)
    assert.near(157, S.Route(W, pt(-70), pt(3070), P.net0, 30), 1e-9)
  end)
  it("flies over known flight points only", function()
    local f = nodes(false)
    f.edges = { { 1, 3, 1500 }, { 3, 2, 1500 } }
    local S, W, P = world(f)
    assert.near(578.571, S.Route(W, pt(0), pt(3000), P.net0, 30), 1e-3)
  end)
  it("takes a line in 180 s, one way", function()
    local S, W, P = world({ docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(20000) } },
      links = { { 1, 2, "boat" } } })
    assert.near(180, S.Route(W, pt(0), pt(20000), P.net0, 30), 1e-9)
    assert.near(3857.143, S.Route(W, pt(20000), pt(0), P.net0, 30), 1e-3)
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
  it("groups the spawns within 100 yd, 3 at least, 400 read at most", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[1] = { spawns = { [12] = { { 10, 10 }, { 12, 10 }, { 10, 12 }, { 12, 12 }, { 50, 50 }, { 51, 50 },
      { 50, 51 }, { 90, 90 }, { -1, -1 } } } }
    local spots = ns.Geo.Spots({ kind = "kill", mobIds = { 1 } })
    assert.are.equal(2, #spots)
    assert.are.same({ 4, 100, 100 }, { spots[1].n, spots[1].p.x, spots[1].p.y })
    assert.are.same({ 3, 500, 500 }, { spots[2].n, spots[2].p.x, spots[2].p.y })
    local many = {}
    for i = 1, 450 do many[i] = { i % 90, 10 } end
    fake.npc[2] = { spawns = { [12] = many } }
    assert.are.equal(400, #ns.Geo.AllSpawns(2))
  end)
  it("chooses the spot of least travel and hunting time", function()
    local _, ns = M.gameData()
    M.useWorld(ns, {})
    local near, far = { p = pt(70), n = 3 }, { p = pt(700), n = 20 }
    local spot, n, kills = ns.Geo.BestSpot({ tg = { kind = "kill", spots = { near, far } }, count = 10 }, pt(0), 7, 30)
    assert.are.equal(far, spot)
    assert.are.same({ 2, 10 }, { n, kills })
  end)
  it("offers the solver the 8 densest spots, none for an escort", function()
    local _, ns = M.gameData()
    local spots = {}
    for i = 1, 10 do spots[i] = { p = pt(i * 1000), n = 20 } end
    local tg = { kind = "kill", mobIds = { 1 }, spots = spots }
    local out = ns.Problem.Spots({ kind = "obj", r = { tg = tg, count = 2 } })
    assert.are.equal(8, #out)
    assert.are.equal(45, out[1].work)
    assert.is_nil(ns.Problem.Spots({ kind = "obj", escort = true, r = { tg = tg, count = 2 } }))
  end)
  it("makes one variant per spot 30 yd or more away", function()
    local S = M.solver()
    local st = M.step("obj", 0, { spots = { { p = pt(20) }, { p = pt(500) } } })
    S.Variants(st)
    assert.are.equal(2, #st.variants)
  end)
end)

describe("FR-025 a leg", function()
  it("starts from one of the 3 network points nearest", function()
    local docks = {}
    for i, x in ipairs({ -100, -110, -120, 130, 20130 }) do docks[i] = { name = "d" .. i, p = pt(x) } end
    local S, W, P = world({ docks = docks, links = { { 4, 5, "boat" } } })
    assert.near(330 * 1.35 / 7 + 180, S.Route(W, pt(0), pt(20130), P.net0, 30), 1e-9)
  end)
  it("costs 480 s with no way, 0 without a point (S.Route only)", function()
    local S, W, P = world()
    assert.are.equal(480, S.Route(W, pt(0), pt(0, 0, 1), P.net0, 30))
    assert.are.equal(0, S.Route(W, nil, pt(0), P.net0, 30))
    assert.are.equal(0, S.Route(W, pt(0), nil, P.net0, 30))
  end)
end)

describe("FR-026 skipped transport banned once", function()
  local flights = { nodes = { { id = 1, p = pt(0), known = true }, { id = 2, p = pt(3000), known = true } },
    edges = { { 1, 2, 3000 }, { 2, 1, 3000 } } }
  local function travel(fields, ban, xs)
    local S, _, P = world(fields, { ban = ban })
    local route = { M.start() }
    for _, x in ipairs(xs) do route[#route + 1] = M.step("take", x) end
    return S.Evaluate(P, route).travel
  end
  it("bans the flights from within 200 yd on the first leg only", function()
    local t = travel(flights, { mode = "flight", from = pt(150) }, { 3000, 0, 3000 })
    assert.near(578.571, t[2], 1e-3)
    assert.near(130, t[3], 1e-9)
    assert.near(130, t[4], 1e-9)
    assert.near(130, travel(flights, { mode = "flight", from = pt(250) }, { 3000 })[2], 1e-9)
  end)
  it("bans the line whose two docks are within 200 yd", function()
    local boat = { docks = { { name = "a", p = pt(0) }, { name = "b", p = pt(20000) } }, links = { { 1, 2, "boat" } } }
    assert.near(3857.143, travel(boat, { mode = "boat", from = pt(150), to = pt(20150) }, { 20000 })[2], 1e-3)
    assert.near(180, travel(boat, { mode = "boat", from = pt(150), to = pt(20250) }, { 20000 })[2], 1e-9)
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
