-- The Roadbook built from the new solver's Result only (specs/004-solver-rewrite T039, FR-003): each kind of
-- step of a Result gives the game step that Geo.SerializeStep saves.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns, log = H.session()
log.fire("ADDON_LOADED", "ForeverQuestPlanner")
env.UnitLevel = function() return 30 end
local Geo = ns.Geo
Geo.KnownNodes = function() return {}, 0 end
-- The flight point of the flight master below, named by the game (spec 007).
ns.OM.FlightNodes = function() return { [3] = { name = "Town, Zone", c = 0, x = 20, y = 0, faction = 3 } } end
env.C_TaxiMap = { GetTaxiNodesForMap = function() return { { nodeID = 3, name = "Ville, Zone" } } end }
Geo.SkillTrainers = function() return { { name = "Trainer", p = { c = 0, x = 700, y = 0 } } } end

local function pt(x, instance) return { c = 0, x = x, y = 0, instance = instance } end

-- Quest 1: to pick up (two places), a kill objective, a profession, a turn-in; quest 2 done in a dungeon.
local wolf = { kind = "kill", name = "Wolf", ref = "npc:5", points = { pt(200) } }
local tasks = {
  [1] = { id = 1, title = "Q1", kind = "take", xp = 450, targets = { wolf }, remaining = { { tg = wolf, count = 4 } } },
  [2] = { id = 2, title = "Q2", kind = "do", xp = 300, targets = {}, remaining = {} },
}
local spot = { p = pt(200), n = 12, r = 40 }
local hearth = { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0, name = "Hearthstone" }
local facts = { player = { pos = pt(0), level = 30, speed = 7 }, world = { recall = { hearth } } }

local function entry(step, x, endAt, extra)
  local e = { step = step, point = pt(x), endAt = endAt, onSpot = 10, xp = 0, level = 30, legs = {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end
local inside = { kind = "turnin", quest = 2, key = "turnin:2", points = { pt(900, "G") } }
local out = { total = 900, xp = 570, mobXP = 120, route = {
  entry({ kind = "take", quest = 1, key = "take:1@100,0", place = 2, places = 2, points = { pt(100) } }, 100, 50),
  entry({ kind = "obj", quest = 1, key = "obj:1:npc:5", target = 1, objective = { kind = "kill", count = 4 },
    cands = { { p = spot.p, spot = spot } } }, 200, 200, { onSpot = 120, xp = 120, point = spot.p }),
  entry({ kind = "skill", quest = 1, key = "skill:1", skill = 186, need = 50, have = 20, name = "Herbalism",
    points = { pt(700) } }, 700, 400, { onSpot = 600 }),
  entry({ kind = "hearth", via = "hearth", p = pt(0), gain = 300, bindDest = true }, 0, 430, { onSpot = 0 }),
  entry({ kind = "bind", inn = { name = "Inn" }, points = { pt(10) } }, 10, 450, { onSpot = 20 }),
  entry({ kind = "fm", node = 3, fm = { id = 77, node = 3, name = "Gryphon master", p = pt(20) }, near = true,
    points = { pt(20) } }, 20, 470),
  entry({ kind = "turnin", quest = 1, key = "turnin:1", points = { pt(30) } }, 30, 500, { xp = 450 }),
  entry({ kind = "dungeon", instance = "G", wave = 0, members = { inside }, points = { pt(900, "G") } }, 900, 900,
    { onSpot = 3600, xp = 300 }),
} }

local ok, route, info = pcall(Geo.FromSolver, facts, out, tasks)
check("Result read: " .. tostring(not ok and route or ""), ok)
if not ok then finish() return end
local saved = {}
for i = 2, #route do saved[i - 1] = Geo.SerializeStep(route[i]) end
local function kinds()
  local k = {}
  for _, rec in ipairs(saved) do k[#k + 1] = rec.kind end
  return table.concat(k, " ")
end
check("every step, in order: " .. kinds(), kinds() == "take obj skill hearth bind fm turnin dungeon")
local take, obj, skill, recall, bind, fm, turnin, dungeon = unpack(saved)
check("pick-up: its place, key, end time and time on the spot", take.key == "take:1@100,0" and take.search.i == 2
  and take.search.n == 2 and take.p.x == 100 and take.at == 50 and take.work == 10 and take.first)
check("objective: its target, count, spot, XP", obj.key == "obj:1:npc:5" and obj.objName == "Wolf"
  and obj.count == 4 and obj.spotN == 12 and obj.spots == 1 and obj.xp == 120 and obj.work == 120)
check("profession: at its trainer, need, have and name", skill.skill.need == 50 and skill.skill.have == 20
  and skill.skill.name == "Herbalism"
  and skill.npc == "Trainer" and skill.p.x == 700 and not skill.nopin)
check("teleport: its source and arrival", recall.via == "hearth" and recall.p.x == 0 and recall.at == 430)
check("bind: at the inn", bind.kind == "bind" and bind.p.x == 10 and bind.task.npc == "Inn" and bind.work == 20)
check("flight master: its hub, activated for later", fm.fmHub.id == 77 and fm.fmHub.node == 3 and fm.laterFM)
check("flight master: titled by its flight point",
  fm.task.title == ns.L["Activate the flight path of "] .. "Ville, Zone")
check("turn-in: the Result's XP", turnin.xp == 450 and turnin.key == "turnin:1")
check("dungeon visit: its members, key, XP", dungeon.key == "dungeon:G#0" and #dungeon.members == 1
  and dungeon.members[1].key == "turnin:2" and dungeon.xp == 300 and dungeon.work == 3600)
check("info: total and XP of the Result", info.total == 900 and info.xp == 570 and info.count == 2)
check("each task's steps in route order", #tasks[1].stops == 4 and tasks[1].stops[1] == route[2]
  and tasks[1].stops[4] == route[8])

finish()
