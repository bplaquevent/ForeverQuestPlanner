-- Facts of the new solver read from the game (specs/004-solver-rewrite, data-model.md): Geo.QuestFacts
-- (Planner.lua), Geo.Facts and the capture (Problem.lua), and the readings of the database they rest on
-- (Geo.lua). Phase 10 adds the solver's half of FR-025.
local Computation = dofile("tests/computation/support.lua")
local pt = Computation.pt

-- One spawn of a monster or an object at QuestieDB coordinate (x, y) of zone 12 (yards: × 10).
local function at(x, y) return { [12] = { { x, y or 0 } } } end

-- The character: level 30 of 60, no XP, no quest objective read from the game.
local function character(env)
  env.UnitLevel = function() return 30 end
  env.UnitXP, env.UnitXPMax = function() return 0 end, function() return 100000 end
  env.GetXPExhaustion = function() return 0 end
  env.debugprofilestop = false -- (no measure of the solver's speed, but where a test makes a clock)
  env.GetMaxPlayerLevel = function() return 60 end
  env.C_QuestLog = { GetQuestObjectives = function() return {} end }
end

-- A session reading made-up QuestieDB rows (Computation.gameData): a level 30 character with the
-- profession levels skills, the trainers of every profession at x = 900. problem: replaces names that
-- Problem.lua imports.
local function game(skills, problem)
  local more = Computation.before("Problem.lua", function(n)
    for k, v in pairs(problem or {}) do n[k] = v end
  end)
  more["QuestData.lua"] = function(n) n.PlayerSkills = function() return skills or {}, {}, true end end
  local env, ns, log, fake = Computation.gameData(more)
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  character(env)
  ns.Geo.SkillTrainers = function() return { { p = pt(900) } } end
  return env, ns, log, fake
end

-- A quest given and turned in by NPC 50 (x = 50), with the rows of extra.
local function quest(fake, id, extra)
  fake.npc[50] = fake.npc[50] or { spawns = at(5) }
  fake.quest[id] = { startedBy = { { 50 } }, finishedBy = { { 50 } } }
  for k, v in pairs(extra or {}) do fake.quest[id][k] = v end
end

-- The task Geo.CustomTask makes of quest id (q: its log entry, if any), without its steps.
local function task(ns, id, q)
  local t = ns.QuestTargets(id)
  return { id = id, kind = q and (q.complete and "turnin" or "do") or "take", targets = t,
    remaining = ns.RemainingTargets(q, t), skillNeed = ns.Geo.SkillNeed(id, q) }
end

local function kinds(steps)
  local out = {}
  for _, s in ipairs(steps) do out[#out + 1] = s.kind end
  return table.concat(out, " ")
end

-- The facts of a list of quests in a session (Geo.Facts), its world left empty.
local function listFacts(ns, ids)
  local Geo = ns.Geo
  Geo.CustomList = function()
    local out = {}
    for _, id in ipairs(ids) do out[#out + 1] = { id = id, title = "Q" .. id } end
    return out
  end
  Geo.ServiceStep = function() return nil end
  Geo.AwaitTags = function() end
  Geo.BestSpot = function() return nil end
  ns.Problem.World = function(P) P.world = {} end
  return Geo.Facts(pt(0))
end

describe("Geo.QuestFacts", function()
  it("gives the pick-up, each objective, the turn-in, each with its points and key", function()
    local _, ns, _, fake = game()
    fake.npc[24] = { spawns = at(10), minLevel = 20 }
    quest(fake, 1, { objectives = { { { 24 } } } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("take obj turnin", kinds(steps))
    assert.are.equal(1, steps[2].quest)
    assert.are.equal(100, steps[2].points[1].x)
    assert.are.equal(1, steps[2].target)
    assert.are.equal(ns.Geo.FactKey("obj", 1, 1), steps[2].key)
    assert.are.equal("kill", steps[2].objective.kind)
    assert.are.equal(6, steps[2].objective.count)
  end)
  it("gives one pick-up step per place where the quest giver may stand", function()
    local _, ns, _, fake = game()
    fake.npc[51] = { spawns = { [12] = { { 10, 10 }, { 60, 10 } } } }
    quest(fake, 1)
    fake.quest[1].startedBy = { { 51 } }
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("take take turnin", kinds(steps))
    assert.are.same({ 1, 2 }, { steps[1].place, steps[2].place })
  end)
  it("binds an escort to the pick-up, at its place or at the turn-in", function()
    local _, ns, _, fake = game()
    ns.Geo.IsEscort = function() return true end
    quest(fake, 1, { triggerEnd = { "Safe", at(30) } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("take obj turnin", kinds(steps))
    assert.is_true(steps[2].escort)
    assert.is_true(steps[2].glue)
    assert.is_nil(steps[3].escort)
    quest(fake, 2)
    steps = ns.Geo.QuestFacts(task(ns, 2), pt(0))
    assert.are.equal("take turnin", kinds(steps))
    assert.is_true(steps[2].escort)
  end)
  it("keeps the dungeon of the points inside one, nothing derived (FR-002)", function()
    local _, ns, _, fake = game()
    fake.npc[24] = { spawns = { [500] = { { -1, -1 } } } }
    quest(fake, 1, { objectives = { { { 24 } } } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("area500", steps[2].points[1].instance)
    assert.is_nil(steps[2].instance)
  end)
end)

describe("Geo.Facts", function()
  it("reads the character, the settings, the quests and the steps of the list", function()
    local _, ns, _, fake = game(nil, { QuestPrereqs = function(id) return {}, id == 1 and { 2, 99 } or {} end })
    quest(fake, 1, { requiredLevel = 28 })
    quest(fake, 2)
    local F = listFacts(ns, { 1, 2 })
    assert.are.equal(30, F.player.level)
    assert.is_nil(F.player.settings)
    assert.are.equal(ns.K.MOB_TIME, F.settings.MOB_TIME)
    assert.are.equal(28, F.quests[1].reqLevel)
    assert.are.same({ all = {}, any = { 2 } }, F.quests[1].prereq)
    assert.is_false(F.quests[1].inLog)
    assert.are.equal("take turnin take turnin", kinds(F.steps))
    assert.are.same({}, F.rules)
  end)
  it("puts the service first, before every other step", function()
    local _, ns, _, fake = game()
    quest(fake, 1)
    ns.Geo.ServicePending = function() return { kind = "repair", p = pt(70), name = "Smith" } end
    local Geo = ns.Geo
    Geo.CustomList = function() return { { id = 1, title = "Q1" } } end
    Geo.AwaitTags = function() end
    Geo.BestSpot = function() return nil end
    ns.Problem.World = function(P) P.world = {} end
    local F = Geo.Facts(pt(0))
    assert.are.equal("service take turnin", kinds(F.steps))
    assert.are.same({ { 1, 2 }, { 1, 3 } }, F.rules)
  end)
  it("gives the steps on the spot first as rules", function()
    local _, ns, _, fake = game()
    quest(fake, 1)
    quest(fake, 2)
    fake.quest[2].finishedBy = { { 52 } }
    fake.npc[52] = { spawns = at(90) }
    local Geo = ns.Geo
    listFacts(ns, { 1, 2 })
    local F = Geo.Facts(pt(0), { near = { keys = { [Geo.StepKey({ kind = "take", task = { id = 2 } })] = true } } })
    assert.are.equal("take turnin take turnin", kinds(F.steps))
    local before = {}
    for _, r in ipairs(F.rules) do
      if r[1] == 3 then before[#before + 1] = r[2] end
    end
    assert.are.same({ 1, 2, 4 }, before)
  end)
  it("fails as the list does when no quest can be located", function()
    local _, ns = game()
    local F, err = listFacts(ns, { 7 })
    assert.is_nil(F)
    assert.are.equal(ns.L["No quest of the list can be located."], err)
  end)
end)

describe("FR-002 facts only", function()
  it("holds no time, XP or spot; each monster objective its monsters' data", function()
    local q2 = { objectives = { { text = "Fang: 1/5", have = 1, need = 5 } } }
    local _, ns, _, fake = game(nil, { LogById = function() return { [2] = q2 } end })
    fake.npc[24] = { spawns = at(10), minLevel = 20, rank = 0 }
    fake.item[7] = { npcDrops = { 24 } }
    ns.Geo.dropDB = { tablePserver = true, GetItemDroprate = function() return { 40 } end }
    quest(fake, 1, { objectives = { { { 24 } } } })
    quest(fake, 2, { objectives = { nil, nil, { { 7 } } } })
    local F = listFacts(ns, { 1, 2 })
    local monsters = 0
    for _, st in ipairs(F.steps) do
      assert.is_nil(st.work)
      assert.is_nil(st.xp)
      assert.is_nil(st.spot)
      for _, m in ipairs(st.objective and st.objective.monsters or {}) do
        monsters = monsters + 1
        assert.are.same({ 24, 20, 0, 1, 1 }, { m.id, m.level, m.rank, m.n, #m.spawns })
      end
    end
    assert.are.equal(2, monsters)
    assert.are.equal(40, F.steps[#F.steps - 1].objective.monsters[1].rate)
  end)
end)

describe("FR-017 numbers follow the database's objectives", function()
  it("gives the bears their number when the wolves stand nowhere", function()
    local _, ns, _, fake = game()
    fake.npc[26] = { spawns = at(10) }
    quest(fake, 1, { objectives = { { { 25 }, { 26 } } }, objectivesText = { "Kill 8 wolves and 5 bears" } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal(5, steps[2].objective.count)
  end)
end)

describe("FR-018 loot needs a located monster", function()
  it("uses the object holding the item when its monster stands nowhere", function()
    local _, ns, _, fake = game()
    fake.object[60] = { spawns = at(6) }
    fake.item[7] = { npcDrops = { 25 }, objectDrops = { 60 } }
    quest(fake, 1, { objectives = { nil, nil, { { 7 } } } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("use", steps[2].objective.kind)
    assert.is_nil(steps[2].objective.monsters)
  end)
end)

describe("FR-019 rank without a level", function()
  it("reads the rank of a monster of unknown level", function()
    local _, ns, _, fake = game()
    fake.npc[24] = { spawns = at(10), rank = 1 }
    quest(fake, 1, { objectives = { { { 24 } } } })
    local m = ns.Geo.QuestFacts(task(ns, 1), pt(0))[2].objective.monsters[1]
    assert.are.equal(1, m.rank)
    assert.is_nil(m.level)
  end)
end)

describe("FR-020 database rates when the drop data is empty", function()
  it("reads the database's correction when Questie gives no rate for the monster", function()
    local _, ns, _, fake = game()
    fake.npc[40] = { spawns = at(1) }
    fake.item[7] = { npcDrops = { 40 } }
    ns.Geo.dropDB = { tablePserver = true, GetItemDroprate = function() return {} end }
    ns.Geo.drops = { fix = { [7] = { [40] = 30 } }, wowhead = {}, pserver = {} }
    quest(fake, 1, { objectives = { nil, nil, { { 7 } } } })
    assert.are.equal(30, ns.Geo.QuestFacts(task(ns, 1), pt(0))[2].objective.monsters[1].rate)
  end)
end)

describe("FR-022 profession level at pick-up", function()
  it("asks the database's level before the pick-up of a quest not in the log", function()
    local _, ns, _, fake = game({ [197] = 120 })
    quest(fake, 1, { requiredSkill = { 197, 150 } })
    local steps = ns.Geo.QuestFacts(task(ns, 1), pt(0))
    assert.are.equal("take skill turnin", kinds(steps))
    local s = steps[2]
    assert.are.same({ 197, 150, 120, true, 900 }, { s.skill, s.need, s.have, s.atPickUp, s.points[1].x })
  end)
  it("keeps a level read in the log's objectives a turn-in requirement", function()
    local _, ns, _, fake = game({ [197] = 120 })
    quest(fake, 1)
    local q = { objectives = { { text = "Tailoring 150", have = 0, need = 1 } } }
    ns.Geo.SkillFromText = function(text) if text:find("150") then return 197, 150 end end
    local steps = ns.Geo.QuestFacts(task(ns, 1, q), pt(0))
    assert.is_false(steps[#steps - 1].atPickUp)
  end)
end)

describe("FR-025 the solver writes no saved data", function()
  it("erases the \"Not here\" marks covering every place before the facts are returned", function()
    local _, ns, _, fake = game()
    fake.npc[51] = { spawns = { [12] = { { 10, 10 }, { 60, 10 } } } }
    quest(fake, 1)
    fake.quest[1].startedBy = { { 51 } }
    local Geo = ns.Geo
    for _, p in ipairs(Geo.StartPlaces(1)) do Geo.DismissPlace(1, p) end
    local F = listFacts(ns, { 1 })
    assert.are.equal("take take turnin", kinds(F.steps))
    assert.is_nil(ns.Settings().dismissedPlaces[1])
  end)
end)

describe("FR-028 the capture holds the facts", function()
  it("saves the facts of the list beside the former problem", function()
    local saved
    local _, ns, _, fake = game(nil, { SaveCapture = function(P) saved = P end,
      PlayerPos = function() return pt(0) end })
    quest(fake, 1)
    local Geo, Pb = ns.Geo, ns.Problem
    listFacts(ns, { 1 })
    Geo.RequestPlan = function(cb) cb(nil, "no plan") end
    Geo.RunSliced = function(co, done)
      assert(coroutine.resume(co))
      done()
    end
    Pb.Grid = function() return 0 end
    Geo.BenchDump()
    assert.is_table(saved.facts)
    assert.are.equal("take turnin", kinds(saved.facts.steps))
    assert.are.equal(saved.world, saved.facts.world)
    assert.are.equal(#Geo.Facts(pt(0)).steps, #saved.facts.steps)
    assert.is_nil(saved.measure)
  end)
  it("measures the evaluations of the list's order for 30 s (SC-006, research R11)", function()
    local saved
    local env, ns, _, fake = game(nil, { SaveCapture = function(P) saved = P end,
      PlayerPos = function() return pt(0) end })
    local ms = 0
    env.debugprofilestop = function()
      ms = ms + 1000
      return ms
    end
    quest(fake, 1)
    local Geo, Pb = ns.Geo, ns.Problem
    listFacts(ns, { 1 })
    Geo.RequestPlan = function(cb) cb(nil, "no plan") end
    Geo.RunSliced = function(co, done)
      while coroutine.status(co) ~= "dead" do assert(coroutine.resume(co)) end
      done()
    end
    Pb.Grid = function() return 0 end
    Geo.BenchDump()
    assert.is_true(saved.measure.evals > 0)
    assert.is_true(saved.measure.seconds >= 30)
  end)
end)
