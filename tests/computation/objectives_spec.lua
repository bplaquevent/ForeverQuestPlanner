-- Roadbook computation, the objectives of a quest (spec 003: FR-011 to FR-019).
-- also tests/test_game_data.lua: "too many sources: quest zone, then level" (the order of the sources kept).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

-- One spawn of a monster or an object at QuestieDB coordinate (x, y) of zone 12 (yards: × 10).
local function at(x, y) return { [12] = { { x, y or 0 } } } end

local function kinds(t)
  local out = {}
  for _, tg in ipairs(t) do out[#out + 1] = tg.kind end
  return table.concat(out, " ")
end

-- The target an item makes for quest 1: kind, points, rate, first monster.
local function itemTarget(ns, item)
  local got
  ns.Geo.AddItemTarget(function(kind, _, points, rate, mob)
    got = { kind = kind, points = points, rate = rate, mob = mob }
  end, item, 1)
  return got
end

describe("FR-011 objectives read in order", function()
  it("reads monsters, objects, items, kill credits, the place to reach, then the source items", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[21] = { spawns = at(1), minLevel = 10 }
    fake.npc[22] = { spawns = at(2) }
    fake.npc[23] = { spawns = at(3) }
    fake.npc[24] = { spawns = at(4) }
    fake.npc[25] = { spawns = at(5) }
    fake.object[60] = { spawns = at(6) }
    fake.item[7] = { npcDrops = { 24 } }
    fake.item[8] = { npcDrops = { 25 } }
    fake.quest[10] = { objectives = { { { 21 }, { 23, nil, 5 } }, { { 60 } }, { { 7 } }, { 21, 3000 },
      { { { 22 }, 22, "Credit" } }, { { 99 } } }, triggerEnd = { "Reach", { [12] = { { 50, 50 } } } },
      requiredSourceItems = { 8 } }
    local t = ns.QuestTargets(10)
    assert.are.equal("kill talk object item kill explore item", kinds(t))
    assert.are.equal(8, t[7].sourceItem)
    assert.are.equal(2, t.missing)
  end)
end)

describe("FR-012 loot / use an object / buy; at most 6 [004 FR-018]", function()
  it("loots an item dropped by monsters or objects, monsters first", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[24] = { spawns = at(4) }
    fake.object[60] = { spawns = at(40, 40) }
    fake.item[7] = { npcDrops = { 24 }, objectDrops = { 60 } }
    local g = itemTarget(ns, 7)
    assert.are.equal("item", g.kind)
    assert.are.equal(2, #g.points)
    assert.are.equal(40, g.points[1].x)
    fake.item[9] = { objectDrops = { 60 } }
    assert.are.equal("object", itemTarget(ns, 9).kind)
  end)
  it("buys it from a vendor of the faction, outside a dungeon, when nothing drops it", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[30] = { spawns = at(1) }
    fake.npc[31] = { spawns = at(2) }
    fake.npc[32] = { spawns = { [500] = { { -1, -1 } } } }
    fake.friendly[31] = false
    fake.item[7] = { vendors = { 30, 31, 32 } }
    local g = itemTarget(ns, 7)
    assert.are.equal("buy", g.kind)
    assert.are.equal(1, #g.points)
  end)
  it("is used at the object when its monsters stand nowhere (004 FR-018)", function()
    local _, ns, _, fake = M.gameData()
    fake.object[60] = { spawns = at(6) }
    fake.item[7] = { npcDrops = { 25 }, objectDrops = { 60 } }
    local g = itemTarget(ns, 7)
    assert.are.equal("object", g.kind)
    assert.is_nil(g.mob)
  end)
  it("looks at 6 sources at most", function()
    local _, ns = M.gameData()
    assert.are.equal(6, #ns.Geo.DropSources("npc", { 1, 2, 3, 4, 5, 6, 7 }, 1))
  end)
end)

describe("FR-013 count needed [004 FR-017]", function()
  local function counts(ns, q, t)
    local out = {}
    for _, r in ipairs(ns.RemainingTargets(q, t)) do out[#out + 1] = r.count end
    return out
  end
  local function tg(kind, name, extra)
    local x = { kind = kind, name = name, points = { pt(0) }, defaultCount = 6 }
    for k, v in pairs(extra or {}) do x[k] = v end
    return x
  end
  it("takes what the log still asks for", function()
    local _, ns = M.gameData()
    local t = { id = 1, tg("kill", "Wolf") }
    assert.are.same({ 7 }, counts(ns, { objectives = { { text = "Wolf: 3/10", have = 3, need = 10 } } }, t))
    assert.are.same({}, counts(ns, { objectives = { { text = "Wolf: 10/10", have = 10, need = 10 } } }, t))
  end)
  it("takes the game's quantity for a quest to pick up", function()
    local env, ns = M.gameData()
    env.C_QuestLog = { GetQuestObjectives = function()
      return { { text = "Wolf: 0/1", type = "monster", numRequired = 1, numFulfilled = 0 } }
    end }
    assert.are.same({ 1 }, counts(ns, nil, { id = 1, tg("kill", "Wolf") }))
  end)
  it("gives the i-th number of the text to the i-th objective of the database, between 2 and 50, else 6 to kill or "
    .. "loot, 1 else (004 FR-017)", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[24], fake.npc[26] = { spawns = at(1) }, { spawns = at(2) }
    fake.object[60] = { spawns = at(3) }
    fake.quest[1] = { objectives = { { { 24 }, { 99 }, { 26 } } },
      objectivesText = { "Slay 8 wolves, 3 bears and 4 boars; 1 rat; 51 bats" } }
    local t = ns.QuestTargets(1)
    assert.are.same({ 8, 4 }, { t[1].defaultCount, t[2].defaultCount })
    fake.quest[2] = { objectives = { { { 24 } }, { { 60 } } } }
    t = ns.QuestTargets(2)
    assert.are.same({ 6, 1 }, { t[1].defaultCount, t[2].defaultCount })
  end)
  it("leaves out a source item in the bags, or no longer needed", function()
    local _, ns, _, fake = M.gameData()
    local src = tg("item", "Remains", { sourceItem = 8, defaultCount = 1 })
    local use = tg("object", "Grave", { needsSource = true, defaultCount = 1 })
    local log = { objectives = { { text = "Grave: 0/1", have = 0, need = 1 } } }
    assert.are.same({ 1, 1 }, counts(ns, log, { id = 1, src, use }))
    fake.bags[8] = 1
    assert.are.same({ 1 }, counts(ns, log, { id = 1, src, use }))
    fake.bags[8] = nil
    log.objectives[1].have = 1
    assert.are.same({}, counts(ns, log, { id = 1, src, use }))
  end)
  it("plans a hidden talk once every listed objective is done", function()
    local _, ns = M.gameData()
    local t = { id = 1, tg("kill", "Wolf"), tg("talk", "Captain", { defaultCount = 1 }) }
    assert.are.same({ 7 }, counts(ns, { objectives = { { text = "Wolf: 3/10", have = 3, need = 10 } } }, t))
    assert.are.same({ 1 }, counts(ns, { objectives = { { text = "Wolf: 10/10", have = 10, need = 10 } } }, t))
  end)
end)

describe("FR-014 sampling, dungeon entrance", function()
  local function spawns(n)
    local list = {}
    for i = 1, n do list[i] = { i, 1 } end
    return { [12] = list }
  end
  it("reads one spawn in ⌊n / 10⌋", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[1], fake.npc[2], fake.npc[3] = { spawns = spawns(25) }, { spawns = spawns(19) }, { spawns = spawns(20) }
    assert.are.same({ 13, 19, 10 }, { #ns.EntityPoints("npc", 1), #ns.EntityPoints("npc", 2),
      #ns.EntityPoints("npc", 3) })
  end)
  it("takes a dungeon's entrance once, moved to the game's entrance with its levels", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[1] = { spawns = { [500] = { { -1, -1 }, { -1, -1 }, { -1, -1 } } } }
    local pts = ns.EntityPoints("npc", 1)
    assert.are.equal(1, #pts)
    assert.are.equal("area500", pts[1].instance)
    ns.OM.Instances = function() return { { c = 0, x = 700, y = 500, minLevel = 20, maxLevel = 30 } } end
    ns.Geo.instances, ns.Geo.dungeonInfo, ns.Geo.npc = nil, {}, {}
    pts = ns.EntityPoints("npc", 1)
    assert.are.same({ 700, 20 }, { pts[1].x, pts[1].lmin })
  end)
  it("keeps every point of a place to reach", function()
    local _, ns, _, fake = M.gameData()
    fake.quest[1] = { triggerEnd = { "Reach", spawns(25) } }
    assert.are.equal(25, #ns.QuestTargets(1)[1].points)
  end)
end)

describe("FR-015 monster level, elite [OQ-005][004 FR-019]", function()
  it("is the rounded mean of the levels", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[1], fake.npc[2], fake.npc[3] = { minLevel = 10, maxLevel = 13 }, { minLevel = 10, maxLevel = 11 }, {}
    assert.are.same({ 12, 11 }, { ns.Geo.MobLevel(1), ns.Geo.MobLevel(2) })
    assert.is_nil(ns.Geo.MobLevel(3))
  end)
  it("marks the elites by rank, even without a level (004 FR-019)", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[1] = { spawns = at(1), minLevel = 10, rank = 1 }
    fake.npc[2] = { spawns = at(2), minLevel = 10, rank = 0 }
    fake.npc[3] = { spawns = at(3), rank = 1 }
    for id = 1, 3 do fake.quest[id] = { objectives = { { { id } } } } end
    assert.are.same({ true, false }, { ns.QuestTargets(1)[1].elite, ns.QuestTargets(2)[1].elite })
    assert.is_true(ns.QuestTargets(3)[1].elite)
  end)
  it("takes a loot's level and rank from its first monster (OQ-005)", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[24] = { spawns = at(1), minLevel = 10, rank = 0 }
    fake.npc[25] = { spawns = at(2), minLevel = 20, rank = 1 }
    fake.item[7] = { npcDrops = { 24, 25 } }
    fake.quest[1] = { objectives = { nil, nil, { { 7 } } } }
    local t = ns.QuestTargets(1)[1]
    assert.are.same({ 10, false }, { t.mobLevel, t.elite })
  end)
end)

describe("FR-016 drop rate [OQ-005][004 FR-020]", function()
  it("averages Questie's rates weighted by the spawns, without the monsters standing nowhere", function()
    local _, ns, _, fake = M.gameData()
    local many = {}
    for i = 1, 100 do many[i] = { i % 90, 1 } end
    fake.npc[40], fake.npc[41], fake.npc[42] = { spawns = { [12] = many } }, { spawns = at(1) }, {}
    fake.item[7] = { npcDrops = { 40, 41, 42 } }
    local rates = { [40] = 10, [41] = 90, [42] = 50 }
    ns.Geo.dropDB = { tablePserver = true, GetItemDroprate = function(_, npc) return { rates[npc] } end }
    assert.near((10 * 100 + 90) / 101, itemTarget(ns, 7).rate, 1e-9)
  end)
  it("reads the database's tables when Questie knows no rate for the monster (004 FR-020)", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[40] = { spawns = at(1) }
    fake.item[7] = { npcDrops = { 40 } }
    ns.Geo.dropDB = { tablePserver = true, GetItemDroprate = function() return {} end }
    ns.Geo.drops = { fix = {}, wowhead = { [7] = { [40] = 30 } }, pserver = {} }
    assert.are.equal(30, itemTarget(ns, 7).rate)
  end)
  it("reads QuestieDB's tables in Questie's order", function()
    local _, ns, _, fake = M.gameData()
    fake.npc[40] = { spawns = at(1) }
    fake.item[7] = { npcDrops = { 40 } }
    local function rate(fix, wowhead, pserver)
      ns.Geo.drops = { fix = { [7] = { [40] = fix } }, wowhead = { [7] = { [40] = wowhead } },
        pserver = { [7] = { [40] = pserver } } }
      return itemTarget(ns, 7).rate
    end
    assert.are.same({ 5, 30, 60, 30, 60 }, { rate(5, 30, 60), rate(-1, 30, 60), rate(nil, 30, 60), rate(nil, 30, nil),
      rate(-2, 30, 60) })
  end)
end)

describe("FR-017 escort by text", function()
  it("recognises an escort by its words, some only with the escort flag", function()
    local _, ns, _, fake = M.gameData()
    fake.quest[1] = { objectivesText = { "Escort Bob to the town." } }
    fake.quest[2] = { triggerEnd = { "Help Bob escape the cave" } }
    fake.quest[3] = { objectivesText = { "Protect the caravan." } }
    fake.quest[4] = { objectivesText = { "Protect the caravan." }, specialFlags = 2 }
    fake.quest[5] = { objectivesText = { "Go with Bob." }, specialFlags = 2 }
    fake.quest[6] = { objectivesText = { "Go with Bob." }, specialFlags = 0 }
    local got = {}
    for id = 1, 6 do got[id] = ns.Geo.IsEscort(id) end
    assert.are.same({ true, true, false, true, true, false }, got)
  end)
end)

describe("FR-018 objectives ordered at preparation [OQ-016]", function()
  local function stops(kind, targets, escort)
    local _, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    ns.Geo.StartPlaces = function() return nil end
    ns.Geo.BestSpot = function() return nil end
    ns.Geo.IsEscort = function() return escort == true end
    local remaining = {}
    for i, tg in ipairs(targets) do remaining[i] = { tg = tg, count = 1 } end
    return ns.MakeStops({ id = 1, kind = kind, xp = 0, remaining = remaining,
      targets = { start = { pt(0) }, finish = { pt(9000) } } }, pt(0), 30)
  end
  local function xs(list, from, to)
    local out = {}
    for i = from, to do out[#out + 1] = list[i].p.x end
    return out
  end
  local function kill(...) return { kind = "kill", points = { ... } } end
  it("goes from the nearest objective to the nearest", function()
    assert.are.same({ 100, 200, 300 }, xs(stops("do", { kill(pt(300)), kill(pt(100)), kill(pt(200)) }), 1, 3))
    assert.are.same({ 100, -100 }, xs(stops("do", { kill(pt(100)), kill(pt(-100)) }), 1, 2))
    assert.are.same({ 100, 150 }, xs(stops("do", { kill(pt(100)), kill(pt(1000), pt(150)) }), 1, 2))
  end)
  it("gets the source item before the objectives using it", function()
    local s = stops("do", { { kind = "talk", points = { pt(10) }, needsSource = true },
      { kind = "item", points = { pt(500) }, sourceItem = 8 } })
    assert.are.same({ "item", "talk" }, { s[1].r.tg.kind, s[2].r.tg.kind })
    assert.is_true(s[2].afterSource)
  end)
  it("starts an escort right after its pick-up", function()
    local s = stops("take", { kill(pt(10)), { kind = "explore", points = { pt(1000) } } }, true)
    assert.are.equal("explore", s[2].r.tg.kind)
  end)
end)

describe("FR-019 raise the profession [OQ-024]", function()
  -- also tests/test_skill_need.lua: the database's level against the log's (OQ-024)
  local function stops(trainer)
    local _, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    ns.Geo.BestSpot = function() return nil end
    ns.Geo.IsEscort = function() return false end
    ns.Geo.NearestSkillTrainer = function() return trainer end
    return ns.MakeStops({ id = 1, kind = "do", xp = 0, skillNeed = { skill = 1, need = 50, have = 20 },
      remaining = { { tg = { kind = "kill", points = { pt(100) } }, count = 1 } },
      targets = { start = { pt(0) }, finish = { pt(9000) } } }, pt(0), 30)
  end
  it("goes to the nearest trainer before the turn-in", function()
    local s = stops({ p = pt(900) })
    assert.are.same({ "obj", "skill", "turnin" }, { s[1].kind, s[2].kind, s[3].kind })
    assert.are.equal(900, s[2].p.x)
  end)
  it("stays at the previous step's point without a trainer", function()
    local s = stops(nil)
    assert.are.equal(100, s[2].p.x)
    assert.are_not.equal(s[1].p, s[2].p)
    assert.is_true(s[2].nopin)
  end)
  it("asks nothing while the professions are not known", function()
    local _, ns, _, fake = M.gameData({ ["QuestData.lua"] = function(n)
      n.PlayerSkills = function() return {}, {}, false end
    end })
    fake.quest[1] = { requiredSkill = { 1, 50 } }
    assert.is_nil(ns.Geo.SkillNeed(1))
  end)
end)
