-- Forever Quest Planner: Roadbook: XP and travel time model, monster spots, priorities.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local Dist, Geo, K, L = ns.Dist, ns.Geo, ns.K, ns.L
local Nearest, PlayerPos, PlayerSkills, QDB, QGet = ns.Nearest, ns.PlayerPos, ns.PlayerSkills, ns.QDB, ns.QGet
local QuestTargets, AllPrereqs, RemainingTargets = ns.QuestTargets, ns.AllPrereqs, ns.RemainingTargets
local Settings, StartPoints, State, TravelSpeed = ns.Settings, ns.StartPoints, ns.State, ns.TravelSpeed
local TurnInText = ns.TurnInText
local UnitTime, WorldPos, scan, LogQuests, SkillName = ns.UnitTime, ns.WorldPos, ns.scan, ns.LogQuests, ns.SkillName
local LogEntry, Normalize, GeoReady = ns.LogEntry, ns.Normalize, ns.GeoReady
local RequestQuestTags, QuestTagsSettled = ns.RequestQuestTags, ns.QuestTagsSettled
local SetKinds = ns.SetKinds
local Guard, Told = ns.Guard, ns.Told

---------------------------------------------------------------------------
-- Profession level needed to turn a quest in (e.g. a profession introduction: "reach 20 in
-- Herbalism"): QuestieDB's requiredSkill, and the objective lines of the quest log naming a
-- profession next to a number. The other quest texts are not read: their numbers next to such a word
-- are quantities ("5 Mining Tools", "Ironforge wants 5 pieces").
---------------------------------------------------------------------------
K.SKILL_TEXT_GAP = 30 -- characters: a number this close to a profession name is its level

local WORD_BYTE = "[%a\128-\255]" -- a letter, accented ones included (bytes of UTF-8)
-- Non-breaking spaces and typographic quotes, apostrophes and dashes: not letters.
local UTF8_PUNCT = { "\194\160", "\194\171", "\194\187", "\226\128[\128-\191]" }

-- First place where name stands as a word of its own in text ("mining" is not in "examining").
local function FindWord(text, name)
  local a, b = text:find(name, 1, true)
  while a do
    if not (text:sub(a - 1, a - 1):find(WORD_BYTE) or text:sub(b + 1, b + 1):find(WORD_BYTE)) then return a, b end
    a, b = text:find(name, a + 1, true)
  end
  return nil
end

function Geo.SkillFromText(text)
  text = text:lower()
  for _, punct in ipairs(UTF8_PUNCT) do text = text:gsub(punct, " ") end
  for skill, p in pairs(ns.PROFESSIONS) do
    for _, name in ipairs(p.en and { p.en, p.name:lower() } or {}) do
      local a, b = FindWord(text, name)
      if a then
        local around = text:sub(math.max(1, a - K.SKILL_TEXT_GAP), b + K.SKILL_TEXT_GAP)
        for n in around:gmatch("(%d+)") do
          local v = tonumber(n)
          if v and v >= 2 and v <= 300 then return skill, v end
        end
      end
    end
  end
  return nil
end

-- { skill, need, have, name } when the character's profession level is below the one needed, nil
-- otherwise (or when it cannot be read). q: the quest log entry, if any.
function Geo.SkillNeed(id, q)
  local skills, _, known = PlayerSkills()
  if not known then return nil end
  local skill, need
  -- QuestieDB's requiredSkill is the level to pick the quest up: the turn-in may ask for more (the
  -- profession introductions: "reach 20"), so the log's objectives are read too and the highest level wins.
  local req = QGet(QDB.Quest, id, "requiredSkill")
  if type(req) == "table" and req[1] and (req[2] or 0) > 0 then skill, need = req[1], req[2] end
  for _, o in ipairs(q and q.objectives or {}) do
    if type(o.text) == "string" then
      local counterless = o.text:gsub("%d+%s*/%s*%d+", "") -- "0/5" counts what is done, it is not a level
      local s2, n2 = Geo.SkillFromText(counterless)
      if s2 and (not skill or (s2 == skill and n2 > need)) then skill, need = s2, n2 end
    end
  end
  if not skill then return nil end
  local have = skills[skill] or 0
  if have >= need then return nil end
  return { skill = skill, need = need, have = have, name = SkillName(skill) or (L["profession"] .. " " .. skill) }
end

-- Warning line of a quest whose turn-in waits for a profession level.
function Geo.SkillNeedText(n)
  return string.format(L["%s %d required to turn in (you: %d)"], n.name, n.need, n.have)
end

-- Time to raise a profession by one point, averaged over every profession (setting "Time per skill point").
K.SKILL_TIME = 20

---------------------------------------------------------------------------
-- Around me
---------------------------------------------------------------------------
State.nearRadius = 500

-- Maps (uiMap) of the current position: the player's map and its parents up to the zone.
local function CurrentMapSet()
  local set, zoneName = {}, nil
  if not (C_Map and C_Map.GetBestMapForUnit) then return set, nil end
  local id, guard = C_Map.GetBestMapForUnit("player"), 0
  while id and id > 0 and guard < 6 do
    local info = C_Map.GetMapInfo(id)
    if info and Enum and Enum.UIMapType and info.mapType <= Enum.UIMapType.Continent then break end
    set[id] = true
    if not info then break end
    if Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Zone then zoneName = info.name end
    id = info.parentMapID
    guard = guard + 1
  end
  return set, zoneName or GetRealZoneText()
end

local function PointInMaps(p, set)
  local ui = p and Geo.AreaUi(p.area)
  return ui and set[ui] or false
end

-- Returns the elements within the radius (in meters), or in the whole current zone (radius = "zone").
local function NearItems(radius)
  local pos = PlayerPos()
  if not pos then return nil, L["Unknown position (in an instance or map unavailable)."] end
  local inside = {}
  local here = CurrentMapSet()
  local function add(it)
    if radius == "zone" then
      if PointInMaps(it.p, here) then inside[#inside + 1] = it end
    elseif it.d <= radius then
      inside[#inside + 1] = it
    end
  end

  for _, q in ipairs(LogQuests()) do
    local t = QuestTargets(q.id)
    if q.complete then
      local p, d = Nearest(t.finish, pos)
      if d and not Geo.SkillNeed(q.id, q) then
        local finisher = TurnInText(q.id)
        add({ kind = "turnin", id = q.id, label = q.title, d = d, p = p, level = q.level,
          giver = finisher and (finisher:match("^(.-) %- ") or finisher) })
      end
    elseif not q.failed then
      for _, r in ipairs(RemainingTargets(q, t)) do
        local p, d = Nearest(r.tg.points, pos)
        if d then
          add({ kind = "step", id = q.id, label = q.title, d = d, p = p, level = q.level,
            extra = (r.tg.name or L["objective"]) .. L[" x"] .. r.count })
        end
      end
    end
  end

  local showLow = Settings().showLowLevel
  for _, en in ipairs(scan.entries or {}) do
    if (showLow or not en.lowLevel) and not en.future and not en.missing then
      local p, d = Nearest(StartPoints(en.id), pos)
      if d then
        -- Quest giver location: the nearest point (an NPC may have several locations).
        local giver = en.starter and en.starter:match("^(.-) %- ") or en.starter
        add({ kind = "take", id = en.id, label = en.name, d = d, p = p, giver = giver,
          rep = en.repMissing, level = en.level, xp = en.xp, lowLevel = en.lowLevel })
      end
    end
  end
  table.sort(inside, function(a, b) return a.d < b.d end)
  return inside
end

---------------------------------------------------------------------------
-- Roadbook: XP / time planning along the route
---------------------------------------------------------------------------
K.SLICE_MS = 15          -- maximum computation time per frame (the computation is spread over several frames)
-- Is the running code part of the spread computation: its coroutine, or the one of a protected call
-- made by it (State.relayed, Geo.GuardInSteps)?
local function InComputation()
  local running = coroutine.running()
  return running ~= nil and (running == State.co or running == State.relayed)
end

-- Spread computation: yields back to the game when the time slice is used up.
function Geo.Yield()
  if debugprofilestop and InComputation() then
    if debugprofilestop() - (State.sliceStart or 0) > K.SLICE_MS then coroutine.yield() end
  end
end

-- ns.Guard for a call that may pause the computation (Geo.Yield, Geo.AwaitTags): Lua 5.1 cannot yield
-- across pcall, so fn runs in a coroutine of its own (coroutine.resume is protected too), whose
-- pauses are passed on to the caller's. Returns as ns.Guard.
function Geo.GuardInSteps(fn, ...)
  local co = coroutine.create(fn)
  local computing = InComputation()
  local follow
  local function resume(...)
    local previous = State.relayed
    if computing then State.relayed = co end
    local function back(...)
      State.relayed = previous
      return follow(...)
    end
    return back(coroutine.resume(co, ...))
  end
  function follow(ok, ...)
    if not ok or coroutine.status(co) == "dead" then return Told(ok, ...) end
    return resume(coroutine.yield(...))
  end
  return resume(...)
end

-- Runs a computation (coroutine calling Geo.Yield) over several frames: it replaces the running one.
-- onDone(its results), onError(message), onReplaced() when a newer one took its place (optional).
function Geo.RunSliced(co, onDone, onError, onReplaced)
  State.co = co
  local function handle(ok, ...)
    if not ok then
      State.co = nil
      onError(...)
    elseif coroutine.status(co) == "dead" then
      State.co = nil
      onDone(...)
    else
      return true
    end
  end
  local function step()
    if State.co ~= co then
      if onReplaced then onReplaced() end
      return
    end
    State.sliceStart = debugprofilestop()
    if handle(coroutine.resume(co)) then C_Timer.After(0, step) end
  end
  step()
end

-- XP to go from the given level to the next one (Classic table, scaled to the game's actual value).
function Geo.XPNeeded(level)
  local base = ns.XP_TABLE[level]
  if not base then return nil end
  local here = ns.XP_TABLE[UnitLevel("player")]
  local real = UnitXPMax and UnitXPMax("player")
  return base * ((here and real and real > 0) and real / here or 1)
end

-- XP to go from each level to the next one: { [level] = XP }.
function Geo.XPNeededTable()
  local needed = {}
  for lv = 1, Geo.MaxLevel() do needed[lv] = Geo.XPNeeded(lv) end
  return needed
end

-- Monster XP (Classic formula: level difference, gray monsters, elites x2).
Geo.MobXP = ns.Solver.MobXP

-- XP of the monsters killed for an objective (kill, or loot an item from monsters).
function Geo.ObjectiveXP(r, plevel)
  local tg = r.tg
  if not tg.mobLevel then return 0 end
  local kills
  if tg.kind == "kill" then kills = r.count
  elseif tg.kind == "item" then kills = r.count * Geo.KillsPerItem(tg)
  else return 0 end
  return math.floor(kills * Geo.MobXP(plevel, tg.mobLevel, tg.elite))
end

---------------------------------------------------------------------------
-- Monster spots: grouping of QuestieDB spawn points into hunting areas
---------------------------------------------------------------------------
K.SPOT_RADIUS = 100   -- m: two spawns closer than this belong to the same spot
K.SPOT_MIN = 3        -- a spot has at least 3 monsters
K.MAX_SPAWNS = 400    -- maximum spawn points read per monster

-- All spawn points of an NPC (outside dungeons), in world coordinates.
function Geo.AllSpawns(id)
  Geo.spawnCache = Geo.spawnCache or {}
  local c = Geo.spawnCache[id]
  if c then return c end
  c = {}
  local spawns = QGet(QDB.Npc, id, "spawns")
  if type(spawns) == "table" then
    for zone, list in pairs(spawns) do
      if type(list) == "table" then
        for _, pt in ipairs(list) do
          if #c >= K.MAX_SPAWNS then break end
          if type(pt) == "table" and pt[1] and pt[1] >= 0 then
            local w = WorldPos(zone, pt[1], pt[2])
            if w then c[#c + 1] = w end
            if #c % 100 == 0 then Geo.Yield() end
          end
        end
      end
    end
  end
  Geo.spawnCache[id] = c
  return c
end

-- Spots of a monster objective (every species that counts), from the most to the least populated.
-- Each spot: { p = most central spawn point, n = number of monsters, r = radius }.
function Geo.Spots(tg)
  if tg.spots ~= nil then return tg.spots or nil end
  if not (tg.mobIds and (tg.kind == "kill" or tg.kind == "item")) then
    tg.spots = false
    return nil
  end
  local pts = {}
  for _, id in ipairs(tg.mobIds) do
    for _, w in ipairs(Geo.AllSpawns(id)) do pts[#pts + 1] = w end
  end
  local clusters = {}
  for _, w in ipairs(pts) do
    local best, bd
    for _, cl in ipairs(clusters) do
      if cl.c == w.c then
        local dx, dy = cl.x - w.x, cl.y - w.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= K.SPOT_RADIUS and (not bd or d < bd) then best, bd = cl, d end
      end
    end
    if best then
      best.pts[#best.pts + 1] = w
      local n = #best.pts
      best.x, best.y = best.x + (w.x - best.x) / n, best.y + (w.y - best.y) / n
    else
      clusters[#clusters + 1] = { c = w.c, x = w.x, y = w.y, pts = { w } }
    end
  end
  local spots = {}
  for _, cl in ipairs(clusters) do
    if #cl.pts >= K.SPOT_MIN then
      local center, cd, rad = nil, nil, 0
      for _, w in ipairs(cl.pts) do
        local dx, dy = w.x - cl.x, w.y - cl.y
        local d = math.sqrt(dx * dx + dy * dy)
        if not cd or d < cd then center, cd = w, d end
        if d > rad then rad = d end
      end
      spots[#spots + 1] = { p = center, n = #cl.pts, r = math.max(rad, 30) }
    end
  end
  table.sort(spots, function(a, b) return a.n > b.n end)
  tg.spots = #spots > 0 and spots or false
  return tg.spots or nil
end

-- Time per monster depending on spot density (close monsters = less walking between fights),
-- plus respawn waiting if more monsters are needed than the spot holds.
function Geo.SpotFactor(spot, kills)
  local n = spot and spot.n or 8
  local f = (n >= 15 and 0.75) or (n >= 8 and 1) or (n >= 4 and 1.25) or 1.6
  if kills and kills > n then f = f * 1.3 end
  return f
end

-- Best spot for an objective: travel from "from" (the solver's travel model: flights, boats and
-- zeppelins included) + hunting time based on density. Returns the spot, the number of spots and
-- the monsters to kill.
function Geo.BestSpot(r, from, speed, plevel)
  local spots = Geo.Spots(r.tg)
  if not spots then return nil end
  local kills = (r.tg.kind == "item") and r.count * Geo.KillsPerItem(r.tg) or r.count
  local W, net = Geo.World(), Geo.Net(speed)
  local best, bc
  for _, sp in ipairs(spots) do
    local travel = ns.Solver.Travel(W, net, plevel, from, sp.p)
    local cost = travel + kills * Geo.MobTime(r.tg) * Geo.SpotFactor(sp, kills)
    if not bc or cost < bc then best, bc = sp, cost end
  end
  return best, #spots, kills
end

-- Quest steps: pick up (if needed), each remaining objective, turn in.
-- Objectives are chained from nearest to nearest starting at the departure point.
-- For monsters, the chosen spot is the most efficient one (travel + density).
-- Each step carries its XP (monsters for an objective, reward for the turn-in).
K.ESCORT_SPEED = 2.5   -- walking speed of an escorted NPC (yd/s)
K.ESCORT_MARGIN = 90   -- ambushes, waiting for the NPC to start
local function MakeStops(task, pos, plevel)
  plevel = plevel or UnitLevel("player")
  local speed = TravelSpeed()
  local t = task.targets
  local stops, from = {}, pos
  if task.kind == "take" then
    local places = task.id and Geo.StartPlaces(task.id, pos)
    if places then
      -- Quest giver moving between places: one step per place to check (search = { i, n }), all
      -- before the objectives; those left go once the quest is picked up (Roadbook.lua).
      for i, p in ipairs(places) do
        stops[#stops + 1] = { task = task, kind = "take", p = p, work = K.OVERHEAD / 2, search = { i = i,
          n = #places } }
      end
      from = places[1]
    else
      local p = Nearest(t.start, pos)
      if not p then return nil end
      stops[#stops + 1] = { task = task, kind = "take", p = p, work = K.OVERHEAD / 2 }
      from = p
    end
  end
  local takes = #stops
  if task.kind ~= "turnin" then
    local todo = {}
    for _, r in ipairs(task.remaining) do todo[#todo + 1] = r end
    -- Escort: it starts at the quest giver, so it comes first, before the other objectives.
    local escortFirst = task.kind == "take" and Geo.IsEscort(task.id)
    -- Source item (QuestieDB requiredSourceItems): the objectives that use it wait for it.
    local sourced = false
    while #todo > 0 do
      local bi, bp, bd, bspot, bspots, bkills
      local onlyExplore, sourceLeft = false, false
      for _, r in ipairs(todo) do if r.tg.sourceItem then sourceLeft = true end end
      if escortFirst then
        -- An escort waiting for the source item comes once the item is obtained.
        for _, r in ipairs(todo) do
          if r.tg.kind == "explore" and not (sourceLeft and r.tg.needsSource) then onlyExplore = true end
        end
      end
      for i, r in ipairs(todo) do
        if not (onlyExplore and r.tg.kind ~= "explore") and not (sourceLeft and r.tg.needsSource) then
          local spot, count, kills = Geo.BestSpot(r, from, speed, plevel)
          local p, d
          if spot then p, d = spot.p, Dist(from, spot.p) else p, d = Nearest(r.tg.points, from) end
          if p and (not bi or (d or math.huge) < bd) then
            bi, bp, bd, bspot, bspots, bkills = i, p, d or math.huge, spot, count, kills
          end
        end
      end
      if not bi then break end
      local r = table.remove(todo, bi)
      local xp = Geo.ObjectiveXP(r, plevel)
      local work = r.count * UnitTime(r.tg)
      if bspot then work = work * Geo.SpotFactor(bspot, bkills) end
      local st = { task = task, kind = "obj", p = bp, work = work, r = r, xp = xp,
        spot = bspot, spots = bspots }
      if r.tg.sourceItem then sourced = true end
      -- After the source item: fixed place in the quest's order (not a free objective).
      if sourced and r.tg.needsSource then st.afterSource = true end
      if r.tg.kind == "explore" and Geo.IsEscort(task.id) then
        -- Escort: the NPC walks (slower than you) and ambushes happen on the way.
        local d = Dist(from, bp) or 0
        st.escort = true
        st.work = math.max(0, d / K.ESCORT_SPEED - d / speed) + K.ESCORT_MARGIN
        -- Right after the pick-up: nothing may come between them (glued to the previous stop).
        if task.kind == "take" and #stops == 1 and takes == 1 then st.glue = true end
      end
      stops[#stops + 1] = st
      from = bp
    end
  end
  -- Profession level to reach before the turn-in: a step at the nearest trainer of the profession
  -- (no place when none is known: it then stays where the route is).
  local need = task.skillNeed
  if need and task.kind ~= "turnin" then
    local trainer = Geo.NearestSkillTrainer(need.skill, from)
    stops[#stops + 1] = { task = task, kind = "skill", p = trainer and trainer.p or Geo.CopyPoint(from),
      work = math.max(1, need.need - need.have) * K.SKILL_TIME, skill = need, npc = trainer and trainer.name,
      nopin = not trainer or nil }
    if trainer then from = trainer.p end
  end
  local f = Nearest(t.finish, from)
  if not f then return nil end
  local turnin = { task = task, kind = "turnin", p = f, work = K.OVERHEAD / 2, xp = task.xp }
  -- Escort without a known destination (no completion trigger): it ends at the turn-in NPC.
  if task.kind == "take" and #stops == 1 and takes == 1 and Geo.IsEscort(task.id) then
    local d = Dist(from, f) or 0
    turnin.escort, turnin.glue = true, true
    turnin.work = turnin.work + math.max(0, d / K.ESCORT_SPEED - d / speed) + K.ESCORT_MARGIN
  end
  stops[#stops + 1] = turnin
  return stops
end

---------------------------------------------------------------------------
-- Facts of a quest for the new solver (specs/004-solver-rewrite, data-model.md): what MakeStops reads,
-- without a time, an XP, a chosen spot or an order of the objectives (spec 004 FR-002)
---------------------------------------------------------------------------
-- Identity of a step among the facts and the game's steps: kind, quest, place of the quest giver or index
-- of the objective in the quest's targets.
function Geo.FactKey(kind, id, index)
  return kind .. ":" .. tostring(id) .. ":" .. tostring(index or "")
end

-- Index of a target in its quest's targets (QuestTargets), or nil.
function Geo.TargetIndex(targets, tg)
  for i, x in ipairs(targets or {}) do
    if x == tg then return i end
  end
  return nil
end

function Geo.CopyPoints(list)
  local out = {}
  for i, p in ipairs(list or {}) do out[i] = Geo.CopyPoint(p) end
  return out
end

-- Kinds of objective of the facts (data-model.md).
K.FACT_KINDS = { item = "loot", object = "use", explore = "place" }

-- The objective of a remaining target r (RemainingTargets): its kind, count, source item, and for monsters
-- each one's level, rank, drop rate, number of spawns and spawns.
function Geo.FactObjective(r)
  local tg = r.tg
  local o = { kind = K.FACT_KINDS[tg.kind] or tg.kind, count = r.count, sourceItem = tg.sourceItem,
    needsSource = tg.needsSource or nil }
  if tg.mobIds and (tg.kind == "kill" or tg.kind == "item") then
    o.monsters = {}
    for i, id in ipairs(tg.mobIds) do
      local spawns = Geo.AllSpawns(id)
      o.monsters[i] = { id = id, level = Geo.MobLevel(id), rank = QGet(QDB.Npc, id, "rank"),
        rate = tg.rates and tg.rates[id], n = #spawns, spawns = spawns }
    end
  end
  return o
end

-- The instance a step's points are in, if any.
function Geo.PointsInstance(points)
  for _, p in ipairs(points) do
    if p.instance then return p.instance end
  end
  return nil
end

-- The fact steps of a task (Geo.CustomTask): pick-up (one step per place where the quest giver may stand),
-- one step per remaining objective, the profession to raise, the turn-in. Each: kind, quest, points,
-- instance, key (Geo.FactKey).
function Geo.QuestFacts(task, pos)
  local id, t, out = task.id, task.targets, {}
  local function add(kind, points, index, extra)
    local st = { kind = kind, quest = id, points = points, instance = Geo.PointsInstance(points),
      key = Geo.FactKey(kind, id, index) }
    for k, v in pairs(extra or {}) do st[k] = v end
    out[#out + 1] = st
    return st
  end
  local escortQuest = Geo.IsEscort(id)
  if task.kind == "take" then
    local places = Geo.StartPlaces(id, pos)
    if places then
      for i, p in ipairs(places) do add("take", { Geo.CopyPoint(p) }, i, { place = i }) end
    else
      add("take", Geo.CopyPoints(t.start))
    end
  end
  local objectives = 0
  if task.kind ~= "turnin" then
    for _, r in ipairs(task.remaining or {}) do
      local index = Geo.TargetIndex(t, r.tg)
      local escort = r.tg.kind == "explore" and escortQuest or nil
      add("obj", Geo.CopyPoints(r.tg.points), index, { target = index, objective = Geo.FactObjective(r),
        escort = escort, glue = escort and task.kind == "take" or nil })
      objectives = objectives + 1
    end
  end
  -- Profession level: the database's (a quest not in the log) to reach before the pick-up (spec 004 FR-022);
  -- the log's before the turn-in. Points: the trainers of the profession (none known: no point).
  local need = task.skillNeed
  if need and task.kind ~= "turnin" then
    local points = {}
    for _, e in ipairs(Geo.SkillTrainers(need.skill)) do points[#points + 1] = Geo.CopyPoint(e.p) end
    add("skill", points, nil, { skill = need.skill, need = need.need, have = need.have,
      atPickUp = task.kind == "take" })
  end
  -- An escort without a known destination (no objective) ends at the turn-in NPC.
  local escortEnd = task.kind == "take" and escortQuest and objectives == 0 or nil
  add("turnin", Geo.CopyPoints(t.finish), nil, { escort = escortEnd, glue = escortEnd })
  return out
end

-- Waits, inside a computation spread over frames, for the game's tags of the quests ids.
function Geo.AwaitTags(ids)
  if RequestQuestTags(ids) then return end
  if not (State.co and coroutine.running() == State.co) then return end
  while not QuestTagsSettled(ids) do coroutine.yield() end
end

function Geo.MaxLevel()
  return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
end

---------------------------------------------------------------------------
-- What a quest is: its types, whether it follows another, its tag, whether to abandon it
---------------------------------------------------------------------------
-- Quest types, deduced from the QuestieDB objectives (several per quest, in this order).
K.QUEST_TYPES = { "escort", "assassination", "slaying", "collect", "gathering", "interaction", "exploration",
  "talk", "reputation", "delivery" }
-- Words of the objective text, for quests whose objectives QuestieDB does not know.
K.QUEST_TYPE_WORDS = {
  slaying = { "%f[%a]kill", "%f[%a]slay", "%f[%a]destroy", "%f[%a]defeat", "%f[%a]exterminate", "%f[%a]eliminate" },
  collect = { "%f[%a]collect%f[%A]", "%f[%a]gather%f[%A]", "%f[%a]obtain%f[%A]", "%f[%a]recover%f[%A]",
    "%f[%a]retrieve%f[%A]", "bring %d", "bring me %d" },
  exploration = { "%f[%a]explore%f[%A]", "%f[%a]scout%f[%A]", "%f[%a]investigate%f[%A]", "%f[%a]locate%f[%A]" },
  interaction = { "%f[%a]use%f[%A]", "%f[%a]place%f[%A]", "%f[%a]plant%f[%A]", "%f[%a]activate%f[%A]" },
}

-- Unique NPC (to assassinate): rare, rare elite or boss, or a single known spawn point.
function Geo.UniqueNpc(id)
  local rank = QGet(QDB.Npc, id, "rank")
  if K.UNIQUE_RANKS[rank] then return true end
  local spawns, n = QGet(QDB.Npc, id, "spawns"), 0
  if type(spawns) == "table" then
    for _, pts in pairs(spawns) do n = n + (type(pts) == "table" and #pts or 0) end
  end
  return n == 1
end

Geo.qtypes = {}
function Geo.QuestTypes(id)
  if not id then return {} end
  local cached = Geo.qtypes[id]
  if cached then return cached end
  local has = {}
  if Geo.IsEscort(id) then has.escort = true end
  local obj = QGet(QDB.Quest, id, "objectives")
  if type(obj) == "table" then
    for _, o in ipairs(obj[1] or {}) do
      local icon = o[3]
      if K.TALK_ICONS[icon] then has.talk = true
      elseif Geo.UniqueNpc(o[1]) then has.assassination = true
      else has.slaying = true end
    end
    if #(obj[2] or {}) > 0 then has.interaction = true end
    for _, o in ipairs(obj[3] or {}) do
      local npcs, objs = QGet(QDB.Item, o[1], "npcDrops"), QGet(QDB.Item, o[1], "objectDrops")
      if type(npcs) == "table" and #npcs > 0 then has.collect = true
      elseif type(objs) == "table" and #objs > 0 then has.gathering = true
      else has.collect = true end -- bought, crafted…
    end
    if #(obj[4] or {}) > 0 then has.reputation = true end
    local givesItem = (tonumber(QGet(QDB.Quest, id, "sourceItemId")) or 0) > 0 -- 0 = no item
    for _, o in ipairs(obj[5] or {}) do
      if givesItem then has.interaction = true -- credit for using the item given by the quest on them
      elseif type(o) == "table" and o[2] and Geo.UniqueNpc(o[2]) then has.assassination = true
      else has.slaying = true end
    end
    if #(obj[6] or {}) > 0 then has.interaction = true end
  end
  if not has.escort and type(QGet(QDB.Quest, id, "triggerEnd")) == "table" then has.exploration = true end
  if not next(has) then
    -- No objective known by QuestieDB (frequent for Forever quests): words of the English text.
    local text = ""
    local ok, t = Guard(QDB.Quest.GetRaw, id, "objectivesText")
    if ok and type(t) == "table" then text = table.concat(t, " "):lower() end
    for kind, words in pairs(K.QUEST_TYPE_WORDS) do
      for _, w in ipairs(words) do
        if text:find(w) then has[kind] = true break end
      end
    end
    if not next(has) then has.delivery = true end -- bring something / someone, or talk to an NPC
  end
  local list = {}
  for _, k in ipairs(K.QUEST_TYPES) do if has[k] then list[#list + 1] = k end end
  Geo.qtypes[id] = list
  return list
end

-- A quest that follows another one (a quest prerequisite in QuestieDB).
function Geo.IsFollowUp(id)
  return id ~= nil and #AllPrereqs(id) > 0
end

-- Game tag of a quest of the log ("Elite", "Dungeon"…), "" if none, nil if not in the log.
function Geo.LogTag(id)
  local q = LogEntry(id)
  return q and (q.tag or "") or nil
end

-- Quests of the log recommended for abandoning (ids), from the last Analyze(); computed again after
-- a quest event (Events.lua clears State.abandonIds), on a fresh capture of the log.
function Geo.ToAbandon(questId)
  if not State.abandonIds then
    Guard(function()
      ns.Snapshot()
      ns.Analyze()
    end)
    State.abandonIds = State.abandonIds or {} -- no new try on each line after an error
  end
  return State.abandonIds[questId] or false
end

-- Whether the game tags a quest of the log as elite (read with the log, QuestLog.lua).
function Geo.IsGameElite(id)
  local q = LogEntry(id)
  return q and q.gameElite or false
end

-- Elite quest: tagged so by the game (quest log), otherwise most of the monsters of its objectives
-- (to kill, or dropping the requested items) are elites in QuestieDB.
Geo.elite = {}
function Geo.IsEliteQuest(id)
  -- A quest has a single game tag ("Dungeon" wins over "Elite"): it only settles the "Elite" case.
  if id and Geo.IsGameElite(id) then return true end
  if not id then return false end
  local v = Geo.elite[id]
  if v ~= nil then return v end
  local mobs = {}
  local obj = QGet(QDB.Quest, id, "objectives")
  if type(obj) == "table" then
    for _, o in ipairs(obj[1] or {}) do
      local icon = o[3]
      if not K.TALK_ICONS[icon] then mobs[#mobs + 1] = o[1] end
    end
    for _, o in ipairs(obj[3] or {}) do
      local drops = QGet(QDB.Item, o[1], "npcDrops")
      for _, n in ipairs(type(drops) == "table" and drops or {}) do mobs[#mobs + 1] = n end
    end
    for _, o in ipairs(obj[5] or {}) do
      if type(o) == "table" and type(o[1]) == "table" then
        for _, n in ipairs(o[1]) do mobs[#mobs + 1] = n end
      end
    end
  end
  local elites = 0
  for _, n in ipairs(mobs) do
    local rank = QGet(QDB.Npc, n, "rank")
    if K.ELITE_RANKS[rank] then elites = elites + 1 end
  end
  v = elites > 0 and elites * 2 >= #mobs
  Geo.elite[id] = v
  return v
end

-- Highest level of a quest whose steps can be brought first (CP.StepLevelOk), from your level (or the
-- required level, if higher); -math.huge for an elite quest when "Include elite quests" is unchecked.
function Geo.MaxQuestLevel(id, plevel, reqLevel)
  local elite = Geo.IsEliteQuest(id)
  if elite and Settings().noElite then return -math.huge end -- "Include elite quests" unchecked
  return math.max(plevel, reqLevel or 0) + (elite and K.MAX_ELITE_GAP or K.MAX_LEVEL_GAP)
end

local function CurrentZoneNames()
  local names = {}
  local function add(n) if n and n ~= "" then names[n] = true end end
  add(GetRealZoneText())
  add(GetZoneText())
  if C_Map and C_Map.GetBestMapForUnit then
    local mapID = C_Map.GetBestMapForUnit("player")
    local info = mapID and C_Map.GetMapInfo(mapID)
    if info then
      add(info.name)
      local parent = info.parentMapID and C_Map.GetMapInfo(info.parentMapID)
      if parent and Enum and Enum.UIMapType and parent.mapType == Enum.UIMapType.Zone then add(parent.name) end
    end
  end
  return names
end

-- Kinds of a group of available quests (SetKinds), or nil. A group takes them when it is an instance's
-- (g.instance), or when all its quests have a kind (a zone is not turned into a PvP one by one quest).
local function GroupKinds(g)
  if not g.instance then
    for _, e in ipairs(g.list) do
      if not e.kind then return nil end
    end
  end
  local kinds = SetKinds(g.list)
  return #kinds > 0 and kinds or nil
end

-- The available quests (scan.entries) a filter of the "Available" tab shows, grouped, the groups in
-- their order. filter: "all", "zone", "dungeon", "pvp", "class", "custom" (the Roadbook list);
-- matches(entry): the search, optional; showLow: low-level quests too. Returns the groups
-- ({ name, kind ("zone", "dungeon", "raid", "pvp", "class"), kinds (all of them, or nil), list = entries }) and the
-- number of quests.
function Geo.AvailableGroups(filter, matches, showLow)
  local zoneNames = filter == "zone" and CurrentZoneNames() or nil
  local hereMaps = filter == "zone" and CurrentMapSet() or {}
  local function StartsHere(e)
    if not GeoReady() then return false end
    for _, pt in ipairs(StartPoints(e.id)) do
      if PointInMaps(pt, hereMaps) then return true end
    end
    return false
  end
  local groups, byKey, total = {}, {}, 0
  -- The groups apart from the places: id (never a place's name) -> title and place in the list.
  local special = { ["#class"] = { name = L["Class"], rank = 1 }, ["#prof"] = { name = L["Professions"], rank = 2 } }
  local function Place(e) return e.instance or e.area or e.starterZone or L["Other"] end
  local function ClassOrPlace(e)
    return (e.isClass and "#class") or (e.isProf and "#prof") or Place(e)
  end
  -- Whether the filter keeps the entry, and the key of its group.
  local function Select(e)
    if filter == "custom" then return Geo.InCustom(e.id), ClassOrPlace(e) end
    -- low-level quest hidden ("Low-level quests" option), or not at the required level yet
    if (e.lowLevel and not showLow) or e.future then return false end
    if filter == "zone" then
      return StartsHere(e) or (e.area and zoneNames[e.area]) or (e.starterZone and zoneNames[e.starterZone])
        or (e.instance and zoneNames[e.instance]), Place(e)
    elseif filter == "dungeon" then
      return e.kind == "dungeon" or e.kind == "raid", Place(e) -- PvP has its own filter
    elseif filter == "pvp" then
      return e.kind == "pvp", Place(e)
    elseif filter == "class" then
      return e.isClass or e.isProf, e.isClass and "#class" or "#prof"
    end
    -- "All": class and profession quests in their own groups (some are not tied to a place,
    -- e.g. the Forever "Crafting" writs), the others by zone.
    return true, ClassOrPlace(e)
  end
  for _, e in ipairs(scan.entries) do
    local keep, key = Select(e)
    if keep and (not matches or matches(e)) then
      local g = byKey[key]
      if not g then
        local s = special[key]
        g = { name = s and s.name or key, rank = s and s.rank, kind = s and "class" or "zone", list = {} }
        byKey[key] = g
        groups[#groups + 1] = g
      end
      g.list[#g.list + 1] = e
      total = total + 1
      if e.instance and key == e.instance then g.instance = true end
    end
  end
  -- The kinds of the groups of places: named in their title, the first one colouring and placing them.
  for _, g in ipairs(groups) do
    if not g.rank then
      g.kinds = GroupKinds(g)
      g.kind = g.kinds and g.kinds[1] or g.kind
    end
  end
  -- Order of the groups: class, professions, dungeons, standard zones, PvP; then alphabetical.
  local function Rank(g)
    if g.rank then return g.rank end -- class, professions
    if g.kind == "pvp" then return 5 end
    if g.kind == "dungeon" or g.kind == "raid" then return 3 end
    return 4
  end
  table.sort(groups, function(a, b)
    local ra, rb = Rank(a), Rank(b)
    if ra ~= rb then return ra < rb end
    return Normalize(a.name) < Normalize(b.name)
  end)
  return groups, total
end

-- Shared with the next files.
ns.CurrentMapSet, ns.MakeStops, ns.NearItems = CurrentMapSet, MakeStops, NearItems
ns.PointInMaps = PointInMaps
