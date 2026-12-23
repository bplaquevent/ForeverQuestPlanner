-- Quest categories (specs/010-stable-quest-categories): one rule for the Quest log, Roadbook and Available
-- tabs, that reads neither the progress of the quest, nor the character's level, nor the other quests.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

local shown = {} -- tab -> the items of its last display
local env, ns, log = H.session(nil, {
  ["Geo.lua"] = function(ns) ns.GeoReady = function() return false end end, -- places on the map: not needed here
  ["UI/ListEngine.lua"] = function(ns)
    ns.RenderList = function(_, tab, items) shown[tab] = items end
  end,
})
log.fire("ADDON_LOADED", "ForeverQuestPlanner") -- the saved variables loaded
local Geo, L, QDB, State = ns.Geo, ns.L, ns.QDB, ns.State
local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(text, part) return plain(text):find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Fake game and QuestieDB
---------------------------------------------------------------------------
local AREAS = { [10] = "Foret", [11] = "Plaine", [12] = "Marais", [500] = "La Mine" }
local PROF_SORT, CLASS_SORT = next(ns.SORT_PROFESSION), next(ns.SORT_CLASS)
while PROF_SORT > 0 do PROF_SORT = next(ns.SORT_PROFESSION, PROF_SORT) end -- 16941: an area in QuestieDB
-- zone: the header of the game's quest log. 8 and 9 are unknown to QuestieDB.
local QUESTS = {
  [1] = { zone = "Foret", zoneOrSort = 10 },
  [2] = { zone = "La Mine", zoneOrSort = 500, tag = 81 },
  [3] = { zone = "Artisanat", zoneOrSort = PROF_SORT },
  [4] = { zone = "Chaman", zoneOrSort = CLASS_SORT },
  [5] = { zone = "Chaman", zoneOrSort = 500, requiredClasses = 64 }, -- a class quest done in a dungeon
  [6] = { zone = "Plaine", zoneOrSort = 11, level = 60 },
  [7] = { zone = "Marais", zoneOrSort = -9999 }, -- the zone of its giver
  [8] = { zone = "Inconnue", unknown = true },
  [9] = { unknown = true },
  [10] = { zone = "Foret", zoneOrSort = 10 },
  [11] = { zone = "Ailleurs", zoneOrSort = 10 }, -- the game and QuestieDB give different zones
  [12] = { zone = "Foret", zoneOrSort = 10, level = 5, xp = 0 }, -- recommended for abandoning
  [13] = { zone = "Saisonnier", zoneOrSort = -22 }, -- a world event's, its giver in Marais
}
local complete, failed, turnedIn, tagLoaded, logIds = {}, {}, {}, {}, {}
local plevel = 30
for id in pairs(QUESTS) do tagLoaded[id] = true end

QDB.Quest = {
  Get = function(id, key)
    local q = QUESTS[id]
    if not q or q.unknown then return nil end
    if key == "name" then return "Q" .. id end
    if key == "startedBy" then return { { 77 } } end
    if key == "finishedBy" then return id ~= 6 and { { 78 } } or nil end -- 6: no finisher
    if key == "questLevel" then return q.level or 30 end
    return q[key]
  end,
  GetAllIds = function() return {} end,
}
QDB.Npc = { Get = function(id, key)
  if key == "name" then return id == 77 and "Donneur" or "Receveur" end
  if key == "spawns" then return { [12] = { { 50, 50 } } } end
end }
QDB.Object, QDB.Item = { Get = function() end }, { Get = function() end }
QDB.dungeons, QDB.dungeonOf = { [500] = { "Mine" } }, { [500] = 500 }
QDB.lib, QDB.xp, QDB.raceMasks = { Enum = {} }, {}, {}

env.Enum = { QuestTag = { Group = 1, PvP = 41, Raid = 62, Dungeon = 81 } }
env.C_Map = { GetAreaInfo = function(a) return AREAS[a] end }
local function inLog(id)
  for i, x in ipairs(logIds) do if x == id then return i end end
end
env.C_QuestLog = {
  GetNumQuestLogEntries = function() return 2 * #logIds end, -- each quest under its own header line
  GetInfo = function(i)
    local id = logIds[math.ceil(i / 2)]
    if i % 2 == 1 then return { title = QUESTS[id].zone, isHeader = true } end
    return { questID = id, title = "Q" .. id, level = QUESTS[id].level or 30 }
  end,
  GetQuestObjectives = function(id)
    return { { text = "Loups : " .. (complete[id] and 5 or 1) .. "/5", finished = complete[id], numFulfilled =
      complete[id] and 5 or 1, numRequired = 5 } }
  end,
  GetQuestTagInfo = function(id)
    local tag = tagLoaded[id] and QUESTS[id].tag
    return tag and { tagID = tag, tagName = "Donjon" } or nil
  end,
  RequestLoadQuestByID = function() end,
  IsComplete = function(id) return complete[id] or false end,
  IsFailed = function(id) return failed[id] or false end,
  IsQuestFlaggedCompleted = function(id) return turnedIn[id] or false end,
  GetLogIndexForQuestID = inLog,
  GetQuestWatchType = function() return nil end,
}
env.GetTime = function() return 0 end
env.GetQuestUiMapID = false
env.GetQuestLogRewardXP = function(id) return QUESTS[id].xp or 100 end
env.GetQuestLogRewardMoney = function() return 0 end
env.GetNumQuestLogRewards = function() return 0 end
env.GetNumQuestLogChoices = function() return 0 end
env.GetQuestDifficultyColor = false
env.C_SkillInfo = {}
env.GetProfessions = function() end
env.IsSpellKnown = function() return false end
env.UnitName = function() return "Test" end
env.UnitClass = function() return "Chaman", "SHAMAN", 7 end
env.UnitRace = function() return "Orc", "Orc", 2 end
env.UnitFactionGroup = function() return "Horde" end
env.UnitLevel = function() return plevel end
env.UnitQuestTrivialLevelRange = function() return 5 end
env.GetRealZoneText = function() return "Foret" end
env.GetZoneText = function() return "" end
env.date = function() return "now" end
local function setLog(ids)
  logIds = ids
  State.abandonIds = nil
  ns.Snapshot()
end

-- what the rule does not read, reduced to what the tests look at
Geo.WithLevel = function(label) return label .. " [n]" end
Geo.QuestTitle = function(title) return title end
Geo.CustomButton = function() return nil end
Geo.ChainQuests = function() return {} end
Geo.RewardLine = function() return nil end
local skillNeed
Geo.SkillNeed = function() return skillNeed end
ns.CP.CurrentFocus = function() return nil end
local bulk = {} -- the lists given to the buttons of the categories
Geo.CustomBulkButtons = function(list)
  bulk[#bulk + 1] = list
  return { text = "add", list = list }, { text = "remove", list = list }
end
ns.panels.groups, ns.panels.avail = {}, {}

---------------------------------------------------------------------------
-- The rule and its facts
---------------------------------------------------------------------------
local function pair(kind, name) return tostring(kind) .. "/" .. tostring(name) end
local function same(what, got, expected) check(what .. ": " .. got .. ", expected " .. expected, got == expected) end
local PROF, CLASS, NONE = "prof/" .. L["Professions"], "class/" .. L["Class"], "zone/" .. L["No zone"]
local EVENT = "event/Saisonnier"

same("rule: type and place first", pair(ns.QuestCategory("raid", "X", true, true, true, "Z")), "raid/X")
same("rule: a type without place takes its name", pair(ns.QuestCategory("pvp", nil)), "pvp/JcJ")
same("rule: profession before class", pair(ns.QuestCategory(nil, nil, true, true, true, "Z")), PROF)
same("rule: class before seasonal", pair(ns.QuestCategory(nil, nil, false, true, true, "Z")), CLASS)
same("rule: seasonal before zone", pair(ns.QuestCategory(nil, nil, false, false, true, "Z")), EVENT)
same("rule: zone", pair(ns.QuestCategory(nil, nil, false, false, false, "Z")), "zone/Z")
same("rule: no zone", pair(ns.QuestCategory()), NONE)

local function logCategory(q) return pair(ns.LogCategory(q)) end
same("log: the game category, not the map", logCategory({ id = 8, zone = "Désolace", mapZone = "Orgrimmar" }),
  "zone/Désolace")
same("log: complete", logCategory({ id = 8, zone = "Désolace", mapZone = "Orgrimmar", complete = true }),
  "zone/Désolace")
same("log: far above the character", logCategory({ id = 8, zone = "Désolace", level = 60 }), "zone/Désolace")
same("log: another map", logCategory({ id = 8, zone = "Désolace", mapZone = "La Mine", isInstance = true }),
  "zone/Désolace")

same("database: zone", pair(ns.IdCategory(1)), "zone/Foret")
same("database: zone of the giver", pair(ns.IdCategory(7)), "zone/Marais")
same("database: profession", pair(ns.IdCategory(3)), PROF)
same("database: class", pair(ns.IdCategory(4)), CLASS)
same("database: seasonal, not its giver's zone", pair(ns.IdCategory(13)), EVENT)
same("log: seasonal", logCategory({ id = 13, zone = "Saisonnier" }), EVENT)
same("database: unknown quest", pair(ns.IdCategory(9)), NONE)
same("class quest in a dungeon, database", pair(ns.IdCategory(5)), "dungeon/La Mine")
same("class quest in a dungeon, log", logCategory({ id = 5, zone = "Chaman", instanceName = "La Mine" }),
  "dungeon/La Mine")

---------------------------------------------------------------------------
-- Grouping, order, titles
---------------------------------------------------------------------------
local function describe(cats)
  local out = {}
  for _, c in ipairs(cats) do
    local ids = {}
    for _, q in ipairs(c.quests) do ids[#ids + 1] = q.id end
    out[#out + 1] = c.key .. "=" .. table.concat(ids, "+")
  end
  return table.concat(out, " ")
end
local OF = { { "zone", "B" }, { "done" }, { "zone", "B" }, { "raid", "B" }, { "zone", "A" } }
local grouped = ns.GroupByCategory({ { id = 5 }, { id = 2 }, { id = 1 }, { id = 4 }, { id = 3 } },
  function(q) return unpack(OF[q.id]) end)
same("grouping: order met, order given", describe(grouped), "zone:A=5 done:=2 zone:B=1+3 raid:B=4")
check("grouping: kind and name kept", grouped[1].kind == "zone" and grouped[1].name == "A" and grouped[2].name == nil)

local function cat(kind, name, n)
  local quests = {}
  for i = 1, n do quests[i] = { id = i } end
  return { kind = kind, name = name, key = kind .. ":" .. (name or ""), quests = quests }
end
local sorted = { cat("raid", "R", 9), cat("dungeon", "D", 2), cat("pvp", "D", 2), cat("zone", "Z", 1), cat("class",
  "C", 3), cat("zone", "Île", 5), cat("zone", "a", 1), cat("prof", "A", 9), cat("done", nil, 1), cat("event", "S", 1) }
table.sort(sorted, ns.CompareCategories)
local keys = {}
for i, c in ipairs(sorted) do keys[i] = c.key end
same("order of the categories", table.concat(keys, " "),
  "done: class:C event:S zone:a zone:Île zone:Z dungeon:D raid:R pvp:D prof:A")

same("title: dungeon", Geo.CategoryTitle("dungeon", "X"), "Donjon : X [n]")
same("title: zone", Geo.CategoryTitle("zone", "Z"), "Z [n]")
same("title: class", Geo.CategoryTitle("class", L["Class"]), L["Class"])

check("turn-in line: the finisher", has(Geo.TurnInLine(1, { zone = "Foret" }), L["Turn in to: "] .. "Receveur"))
check("turn-in line: no finisher, the zone", has(Geo.TurnInLine(6, { zone = "Plaine" }), L["Turn in to: "] .. "Plaine"))
local NEED = { skill = 1, need = 20, have = 5, name = "Herboristerie" }
skillNeed = NEED
check("turn-in line: profession level", has(Geo.TurnInLine(1, {}), Geo.SkillNeedText(NEED)))
skillNeed = nil

---------------------------------------------------------------------------
-- The tabs: quest -> key of its category, texts and headers
---------------------------------------------------------------------------
-- items: a list as displayed. Returns quest id -> key, quest id -> text, key -> header, the keys in order.
local function read(items)
  local keyOf, textOf, headers, order, key = {}, {}, {}, {}, nil
  for _, it in ipairs(items) do
    if it.header then
      key = it.key
      headers[key] = it
      order[#order + 1] = key
    else
      local id = it.questID or it.linkQuest
      if id then keyOf[id], textOf[id] = key, it.text end
    end
  end
  return keyOf, textOf, headers, order
end
local function questLog()
  ns.RenderTodo(ns.Analyze())
  return read(shown.groups)
end
-- done: quests turned in, kept for the steps done of the route; query: the words of the search.
local function roadbook(ids, done, query)
  local route = { {} }
  for _, id in ipairs(done or {}) do route[#route + 1] = { task = { id = id, title = "Q" .. id, level = 30 } } end
  local list = {}
  for _, id in ipairs(ids) do list[#list + 1] = { id = id, title = "Q" .. id, level = QUESTS[id].level or 30 } end
  Geo.CustomRec().list = list
  local items = {}
  Geo.RoadbookQuestItems(items, { route = route, info = {} }, query or {})
  local keyOf, textOf, headers, order = read(items)
  for id, k in pairs(keyOf) do keyOf[id] = k:gsub("^rbq:", "") end
  return keyOf, textOf, headers, order
end
local function list(keyOf)
  local ids, out = {}, {}
  for id in pairs(keyOf) do ids[#ids + 1] = id end
  table.sort(ids)
  for i, id in ipairs(ids) do out[i] = id .. "=" .. keyOf[id] end
  return table.concat(out, " ")
end

-- User story 1: a quest stays in its category while it progresses
local ALL = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
local EXPECTED = "1=zone:Foret 2=dungeon:La Mine 3=prof:" .. L["Professions"] .. " 4=class:" .. L["Class"] ..
  " 5=dungeon:La Mine 6=zone:Plaine 7=zone:Marais 8=zone:Inconnue 9=zone:" .. L["No zone"]
setLog(ALL)
local before, texts = questLog()
same("quest log, in progress", list(before), EXPECTED)
check("in progress: what is left to do", has(texts[1], "Loups : 1/5") and not has(texts[1], L["Turn in to: "]))
same("Roadbook, in progress", list((roadbook(ALL))), EXPECTED)
for _, id in ipairs(ALL) do complete[id] = true end
setLog(ALL)
local after, turnin, headers = questLog()
same("quest log, ready to turn in", list(after), EXPECTED)
local told = true
for _, id in ipairs(ALL) do told = told and has(turnin[id], L["Turn in to: "]) end
check("ready to turn in: whom to turn in to", told)
check("no category of a state", not (headers.turnin or headers.singles or headers.later))
local rb, rbText = roadbook(ALL)
same("Roadbook, ready to turn in", list(rb), EXPECTED)
check("Roadbook: whom to turn in to", has(rbText[1], L["Turn in to: "] .. "Receveur"))
skillNeed = NEED
local _, needText = questLog()
check("quest log: the profession level still needed", has(needText[3], Geo.SkillNeedText(NEED)))
local _, needRoadbook = roadbook(ALL)
check("Roadbook: the profession level still needed", has(needRoadbook[3], Geo.SkillNeedText(NEED)))
skillNeed = nil

complete = { [10] = true }
setLog({ 1, 10, 2 })
ns.journalStates.turnin = true
same("filter \"To turn in\": the complete quest alone, in its category", list((questLog())), "10=zone:Foret")
ns.journalStates.turnin = nil
complete = {}

setLog({ 6 })
same("level 60 at level 30: its zone", list((questLog())), "6=zone:Plaine")
same("Roadbook: the same", list((roadbook({ 6 }))), "6=zone:Plaine")
plevel = 58
setLog({ 6 })
same("at level 58: unchanged", list((questLog())), "6=zone:Plaine")
same("Roadbook at level 58: unchanged", list((roadbook({ 6 }))), "6=zone:Plaine")
plevel = 30

turnedIn[10] = true
setLog({ 1, 2 })
local withDone, _, doneHeaders, order = roadbook({ 1, 2 }, { 10 })
same("Roadbook: turned in", list(withDone), "1=zone:Foret 2=dungeon:La Mine 10=done:")
check("turned in: first, titled, without button", order[1] == "rbq:done:" and has(doneHeaders["rbq:done:"].label,
  L["Turned in"]) and not doneHeaders["rbq:done:"].b3)
turnedIn = {}

failed[1] = true
setLog({ 1, 12 })
local analysis = ns.Analyze()
check("to abandon: the failed quest and the one without interest", #analysis.abandon == 2)
local toDrop, dropText = questLog()
same("to abandon: in their category", list(toDrop), "1=zone:Foret 12=zone:Foret")
check("to abandon: marked", has(dropText[12], L["[To abandon] "]))
complete[1], complete[12] = true, true
setLog({ 1, 12 })
check("complete: never recommended for abandoning", #ns.Analyze().abandon == 0)
complete, failed = {}, {}

-- FR-011: number, level range, buttons, folding
local function listed(button)
  local ids = {}
  for _, q in ipairs(button and button.list or {}) do ids[#ids + 1] = q.id end
  table.sort(ids)
  return table.concat(ids, "+")
end
setLog({ 1, 10, 2 })
local _, _, head = questLog()
local forest = head["zone:Foret"]
check("quest log: number and level range", has(forest.label, "Foret [n] - ") and has(forest.label, "2 "))
check("quest log: buttons of the quests of the category", forest.b1.text == "add" and forest.b2.text == "remove"
  and listed(forest.b1) == "1+10" and listed(forest.b2) == "1+10")
check("quest log: kind of the header", forest.kind == "zone" and head["dungeon:La Mine"].kind == "dungeon")
local _, _, again = questLog()
check("quest log: same folding key at the next display", again["zone:Foret"] ~= nil)
local _, _, rhead = roadbook({ 1, 10, 2 })
local rforest = rhead["rbq:zone:Foret"]
check("Roadbook: number and level range", has(rforest.label, "Foret [n] - ") and has(rforest.label, "2 "))
check("Roadbook: \"Remove all\" only", rforest.b3.text == "remove" and listed(rforest.b3) == "1+10"
  and not rforest.b1 and not rforest.b2)
check("Roadbook: title of a dungeon", has(rhead["rbq:dungeon:La Mine"].label, "Donjon : La Mine [n]"))

-- FR-013: one order in every tab
local IN_ORDER = "class:" .. L["Class"] .. " event:Saisonnier zone:Foret zone:Marais zone:Plaine" ..
  " dungeon:La Mine prof:" .. L["Professions"]
setLog({ 3, 2, 6, 7, 13, 1, 10, 4 })
local _, _, _, logOrder = questLog()
same("order of the quest log", table.concat(logOrder, " "), IN_ORDER)
local _, _, _, bookOrder = roadbook({ 3, 2, 6, 7, 13, 1, 10, 4 })
same("order of the Roadbook", table.concat(bookOrder, " "):gsub("rbq:", ""), IN_ORDER)

-- User story 2: a category does not depend on the other quests
setLog({ 6, 1, 10, 2 })
local two, _, twoHeads = questLog()
check("a zone with a single quest: its own category", twoHeads["zone:Plaine"]
  and has(twoHeads["zone:Plaine"].label, Geo.CategoryTitle("zone", "Plaine")))
local rTwo, _, rTwoHeads = roadbook({ 6, 1, 10, 2 })
check("Roadbook: a zone with a single quest", rTwoHeads["rbq:zone:Plaine"]
  and has(rTwoHeads["rbq:zone:Plaine"].label, Geo.CategoryTitle("zone", "Plaine")))
setLog({ 6, 1, 2 })
two[10], rTwo[10] = nil, nil
same("a quest leaves the log: the others do not move", list((questLog())), list(two))
same("a quest leaves the list: the others do not move", list((roadbook({ 6, 1, 2 }))), list(rTwo))
setLog({ 6, 1, 10, 2 })
State.todoQuery = { "q10" }
same("search keeping one quest of two", list((questLog())), "10=zone:Foret")
State.todoQuery = {}
same("Roadbook: search keeping one quest of two", list((roadbook({ 6, 1, 10, 2 }, nil, { "q10" }))), "10=zone:Foret")

-- User story 3: the same category in every tab
-- The entries of the Available tab, as the scan makes them (Available.lua).
local function entries(ids)
  local ctx, out = ns.BuildScanContext(), {}
  for _, id in ipairs(ids) do
    local e = ns.CheckAvailable(id, ctx)
    if e then
      local kind, _, _, tagged = ns.IdKind(id)
      e.kind, e.tagged = kind, tagged
      out[#out + 1] = e
    end
  end
  return out
end
local function available(filter)
  local keyOf = {}
  for _, g in ipairs((Geo.AvailableGroups(filter, nil, true))) do
    for _, e in ipairs(g.quests) do keyOf[e.id] = g.key end
  end
  return keyOf
end
local function database(ids)
  local keyOf = {}
  for _, id in ipairs(ids) do
    local kind, name = ns.IdCategory(id)
    keyOf[id] = kind .. ":" .. name
  end
  return keyOf
end
local TAKEN = { 1, 2, 3, 4, 5, 7 }
local STAGES = "1=zone:Foret 2=dungeon:La Mine 3=prof:" .. L["Professions"] .. " 4=class:" .. L["Class"] ..
  " 5=dungeon:La Mine 7=zone:Marais"
setLog({})
ns.scan.entries, ns.scan.dirty = entries(TAKEN), false
same("available", list(available("all")), STAGES)
same("available, in the Roadbook list", list((roadbook(TAKEN))), STAGES)
same("available, by the database", list(database(TAKEN)), STAGES)
local everywhere = available("all")
for _, filter in ipairs({ "zone", "dungeon", "pvp", "class", "custom" }) do
  local kept, moved = 0, false
  for id, key in pairs(available(filter)) do
    kept = kept + 1
    moved = moved or key ~= everywhere[id]
  end
  check("filter " .. filter .. ": same categories", not moved and (kept > 0 or filter == "pvp"))
end

bulk = {}
ns.RenderAvailable()
local _, _, availHead, availOrder = read(shown.avail)
same("order of the Available tab", table.concat(availOrder, " "), "class:" .. L["Class"] ..
  " zone:Foret zone:Marais dungeon:La Mine prof:" .. L["Professions"])
local mine = availHead["dungeon:La Mine"]
check("available: title, level range and number", has(mine.label, "Donjon : La Mine [n] - ") and has(mine.label, "2 "))
check("available: buttons of the quests of the category", listed(mine.b1) == "2+5" and listed(mine.b2) == "2+5"
  and mine.b1.text == "add" and mine.b2.text == "remove" and #bulk == 5)
ns.RenderAvailable()
local _, _, availAgain = read(shown.avail)
check("available: same folding key at the next display", availAgain["dungeon:La Mine"] ~= nil)

setLog(TAKEN)
same("picked up: quest log", list((questLog())), STAGES)
same("picked up: Roadbook", list((roadbook(TAKEN))), STAGES)

setLog({})
ns.scan.entries = entries({ 11 })
same("two zones: QuestieDB's before the pick-up", list(available("all")), "11=zone:Foret")
setLog({ 11 })
same("two zones: the game's in the quest log", list((questLog())), "11=zone:Ailleurs")
same("two zones: the game's in the Roadbook", list((roadbook({ 11 }))), "11=zone:Ailleurs")

QUESTS[1].tag, tagLoaded[1] = 62, false -- a raid quest whose type the game has not given yet
setLog({})
ns.scan.entries = entries({ 1 })
same("type not loaded: the zone", list(available("all")) .. " " .. list((roadbook({ 1 }))), "1=zone:Foret 1=zone:Foret")
tagLoaded[1] = true
ns.scan.entries = entries({ 1 })
same("type loaded: its type", list(available("all")) .. " " .. list((roadbook({ 1 }))), "1=raid:Foret 1=raid:Foret")

finish()
