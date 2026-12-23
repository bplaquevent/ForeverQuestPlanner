-- Forever Quest Planner: what a quest is: kind (dungeon, raid, PvP) and category; what the captured ones
-- are worth: interest of their rewards, quests to abandon (Analyze).

local _, ns = ...
local AreaName, ChainInfo, ChainText, GameTag = ns.AreaName, ns.ChainInfo, ns.ChainText, ns.GameTag
local IsClassMeta, IsProfMeta, IsProfessionHeader, K = ns.IsClassMeta, ns.IsProfMeta, ns.IsProfessionHeader, ns.K
local GiverText, L, LogEntry, LogRecord, MoneyText = ns.GiverText, ns.L, ns.LogEntry, ns.LogRecord, ns.MoneyText
local IsEventMeta, Normalize = ns.IsEventMeta, ns.Normalize
local MoneyThreshold, QDB, QGet, QuestMeta, State = ns.MoneyThreshold, ns.QDB, ns.QGet, ns.QuestMeta, ns.State
local TagKind, TrivialRange, TurnInText = ns.TagKind, ns.TrivialRange, ns.TurnInText

---------------------------------------------------------------------------
-- Reward analysis (items)
---------------------------------------------------------------------------
local GetItemInfoCompat = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

local function EquippedItemLevel(slot)
  local link = GetInventoryItemLink("player", slot)
  if link then
    local _, _, _, ilvl = GetItemInfoCompat(link)
    return ilvl or 0
  end
  -- An empty off hand beside a two-hand weapon: that weapon is what an off-hand item replaces.
  local main = slot == 17 and GetInventoryItemLink("player", 16)
  if main then
    local _, _, _, ilvl, _, _, _, _, equipLoc = GetItemInfoCompat(main)
    if equipLoc == "INVTYPE_2HWEAPON" then return ilvl or 0 end
  end
  return 0
end

-- Lowest item level you wear where an item of this equip location goes, or nil if it cannot be worn.
local function WornItemLevel(equipLoc)
  local slots = SLOTS[equipLoc]
  if not slots then return nil end
  local worst = math.huge
  for _, s in ipairs(slots) do worst = math.min(worst, EquippedItemLevel(s)) end
  return worst
end

-- Returns true + reason if the item is interesting, false otherwise, nil if unknown (not cached).
local function EvaluateItem(link, isUsable)
  if not link then return nil end
  local name, _, _, ilvl, _, _, _, _, equipLoc = GetItemInfoCompat(link)
  if not name then return nil end
  if equipLoc == "INVTYPE_BAG" then return true, name .. L[" (bag)"] end
  local worst = WornItemLevel(equipLoc)
  if not worst or isUsable == false then return false end
  if (ilvl or 0) > worst then return true, name .. L[" (upgrade)"] end
  return false
end

local function GetRewardInterest(questID)
  local unknown = false
  local function scan(kind, count, infoFn)
    for i = 1, count do
      local link = GetQuestLogItemLink and GetQuestLogItemLink(kind, i, questID)
      local isUsable
      if infoFn then
        local ok, _, _, _, _, usable = pcall(infoFn, i, questID)
        if ok then isUsable = usable end
      end
      local good, reason = EvaluateItem(link, isUsable)
      if good then return reason end
      if good == nil then unknown = true end
    end
  end
  local nRewards = GetNumQuestLogRewards and select(2, pcall(GetNumQuestLogRewards, questID)) or 0
  local nChoices = GetNumQuestLogChoices and select(2, pcall(GetNumQuestLogChoices, questID, true)) or 0
  if type(nRewards) ~= "number" then nRewards = 0 end
  if type(nChoices) ~= "number" then nChoices = 0 end
  local reason = scan("reward", nRewards, GetQuestLogRewardInfo) or scan("choice", nChoices, GetQuestLogChoiceInfo)
  return reason, unknown
end

local function RemainingObjectives(q)
  local parts = {}
  for _, o in ipairs(q.objectives or {}) do
    if not o.finished and o.text then parts[#parts + 1] = o.text end
  end
  return table.concat(parts, K.DESC_SEP)
end

---------------------------------------------------------------------------
-- What a quest is: its kind (dungeon, raid, PvP) and its category, the same in every tab
---------------------------------------------------------------------------
-- Localized names of the dungeons known by QuestieDB (to recognize quest log categories).
local dungeonNameSet
local function DungeonNames()
  if dungeonNameSet then return dungeonNameSet end
  dungeonNameSet = {}
  for areaId in pairs(QDB.dungeonOf) do
    local n = AreaName(areaId)
    if n then dungeonNameSet[n] = true end
  end
  return dungeonNameSet
end

-- What a quest is, when it is done in a group: kind ("pvp", "raid", "dungeon", or nil) and the name of
-- its place. The game's tag first; without it, an instance known to QuestieDB, or named by the game category,
-- is a dungeon. The map of the quest is not read: it may follow the step in progress. tagged: the kind is
-- the game's tag, not deduced from the instance.
local function LogKind(q) -- captured quest
  local instance = q.instanceName or (q.zone and DungeonNames()[q.zone] and q.zone) or nil
  local kind = q.gameKind or (instance and "dungeon") or nil
  return kind, kind and (instance or q.zone) or nil, q.gameKind ~= nil
end

local function IdKind(id) -- quest out of the log: its tag once loaded (QuestTags.lua), QuestieDB
  local sort = QGet(QDB.Quest, id, "zoneOrSort") or 0
  local d = sort > 0 and QDB.dungeonOf[sort] or nil
  local instance = d and AreaName(d) or nil
  local tagKind = TagKind(GameTag(id))
  local kind = tagKind or (instance and "dungeon") or nil
  return kind, kind and (instance or (sort > 0 and AreaName(sort))) or nil, instance, tagKind ~= nil
end

local function QuestKind(id)
  local q = LogEntry(id)
  if q then return LogKind(q) end
  local kind, place, _, tagged = IdKind(id)
  return kind, place, tagged
end

-- The kinds a set of quests shows (an instance visit): all of them, in
-- K.KIND_ORDER. quests: { kind, tagged } each. A dungeon only deduced from an instance counts when no
-- quest of the set is tagged: a battleground quest without tag does not make the set a dungeon's.
local function SetKinds(quests)
  local tagged, any = {}, {}
  for _, q in ipairs(quests) do
    if q.kind then
      any[q.kind] = true
      if q.tagged then tagged[q.kind] = true end
    end
  end
  local found, out = next(tagged) and tagged or any, {}
  for _, kind in ipairs(K.KIND_ORDER) do
    if found[kind] then out[#out + 1] = kind end
  end
  return out
end

-- The names of kinds ("Raid, PvP"), and a title: the names, then the place.
local function KindNames(kinds)
  local names = {}
  for i, kind in ipairs(kinds) do names[i] = K.KIND_LABEL[kind] end
  return table.concat(names, ", ")
end

local function KindTitle(kinds, place)
  return string.format(L["%s: %s"], KindNames(kinds), place)
end

-- Category of a quest (kind, name), the first that applies: its type and place ("dungeon", "raid", "pvp"),
-- "prof", "class", "event" (world events), "zone". It belongs to the quest: neither its progress, the
-- character's level nor the other quests play a part. kind, place: its type (LogKind, IdKind), or nil;
-- zone: its zone, or nil.
local function QuestCategory(kind, place, isProf, isClass, isEvent, zone)
  if kind then return kind, place or K.KIND_LABEL[kind] end
  if isProf then return "prof", L["Professions"] end
  if isClass then return "class", L["Class"] end
  if isEvent then return "event", L["Seasonal"] end
  return "zone", zone or L["No zone"]
end

-- Whether a captured quest is a class one, a profession one: its game category, or QuestieDB.
local function LogClassProf(q)
  local m = QuestMeta(q.id)
  local isClass = (q.zone == UnitClass("player")) or (m and IsClassMeta(m)) or false
  local isProf = IsProfessionHeader(q.zone) or (m and IsProfMeta(m)) or false
  return isClass, isProf
end

-- Category of a captured quest; its zone is its game category (the header of the game's quest log).
local function LogCategory(q)
  local kind, place = LogKind(q)
  local isClass, isProf = LogClassProf(q)
  local m = QuestMeta(q.id)
  return QuestCategory(kind, place, isProf, isClass, m and IsEventMeta(m), q.zone)
end

-- Category of a quest out of the log; its zone is QuestieDB's, or without one its quest giver's.
local function IdCategory(id)
  local kind, place = IdKind(id)
  local m = QuestMeta(id)
  local sort = QGet(QDB.Quest, id, "zoneOrSort") or 0
  local zone = sort > 0 and AreaName(sort) or nil
  if not zone then
    local _, giverZone = GiverText(QGet(QDB.Quest, id, "startedBy"))
    zone = giverZone
  end
  return QuestCategory(kind, place, m and IsProfMeta(m), m and IsClassMeta(m), m and IsEventMeta(m), zone)
end

-- The quests under their categories: { { kind, name, key (its identity), quests } }, the categories in the
-- order met, the quests in the order given. categoryOf(quest): its kind and name.
local function GroupByCategory(quests, categoryOf)
  local cats, byKey = {}, {}
  for _, q in ipairs(quests) do
    local kind, name = categoryOf(q)
    local key = kind .. ":" .. (name or "")
    local c = byKey[key]
    if not c then
      c = { kind = kind, name = name, key = key, quests = {} }
      byKey[key] = c
      cats[#cats + 1] = c
    end
    c.quests[#c.quests + 1] = q
  end
  return cats
end

-- Order of the categories, the same in every tab (table.sort): by type ("done", turned in: Roadbook tab only),
-- then alphabetical. It does not depend on their number of quests.
local CATEGORY_RANK = { done = 1, class = 2, event = 3, zone = 4, dungeon = 5, raid = 6, pvp = 7, prof = 8 }
local function CompareCategories(x, y)
  local rx, ry = CATEGORY_RANK[x.kind], CATEGORY_RANK[y.kind]
  if rx ~= ry then return rx < ry end
  local nx, ny = Normalize(x.name or ""), Normalize(y.name or "")
  if nx ~= ny then return nx < ny end
  return x.key < y.key
end

---------------------------------------------------------------------------
-- Quest log analysis: the quests by category, those to abandon
---------------------------------------------------------------------------
-- Analysis of the last quest log capture, without capturing: the caller captures first (Snapshot)
-- when it needs the log as it is now. Returns { count, abandon = { { quest, reason } }, categories (every
-- quest of the log, GroupByCategory) }.
local function Analyze()
  local e = LogRecord()
  local result = { abandon = {}, categories = {} }
  State.abandonIds = {} -- for the icon in front of the titles (Geo.ToAbandon)
  if not e then return result end
  result.count = #e.quests

  local plevel = UnitLevel("player")
  local range = TrivialRange()
  local quests = {}

  for _, captured in ipairs(e.quests) do
    -- a copy: what the analysis adds (_chain, _abandon…) never goes into the saved data
    local q = {}
    for k, v in pairs(captured) do q[k] = v end
    quests[#quests + 1] = q
    local level = q.level or 0
    local isClass, isProf = LogClassProf(q)
    local trivial = level > 0 and level < plevel - range
    local xpUseful = not trivial and (q.xp == nil or q.xp > 0)
    local chain = QuestMeta(q.id) and ChainInfo(q.id, plevel, range)
    local chainUseful = chain and chain.count > 0 and (chain.useful or chain.hasClass or chain.hasProf) or false
    local itemReason, itemUnknown = GetRewardInterest(q.id)
    local moneyUseful = (q.money or 0) >= MoneyThreshold(plevel)

    q._isClass, q._isProf, q._itemReason = isClass, isProf, itemReason
    q._chain = ChainText(chain)
    q._turnIn = TurnInText(q.id)

    q._abandon = nil
    if not q.complete then
      if q.failed then
        q._abandon = L["Failed quest"]
      elseif not (isClass or isProf or xpUseful or itemReason or itemUnknown or chainUseful or moneyUseful) then
        local why = {}
        why[#why + 1] = trivial and string.format(L["gray (level %d)"], level) or L["no XP"]
        why[#why + 1] = L["no useful item"]
        why[#why + 1] = (q.money and q.money > 0) and string.format(L["little money (%s)"], MoneyText(q.money))
          or L["no money"]
        if chain and chain.count > 0 then
          why[#why + 1] = string.format(L["gray follow-up (%d quest(s))"], chain.count)
        else
          why[#why + 1] = L["no follow-up"]
        end
        q._abandon = table.concat(why, ", ")
      end
      if q._abandon then
        result.abandon[#result.abandon + 1] = { quest = q, reason = q._abandon }
        State.abandonIds[q.id] = true
      end
    end
  end

  result.categories = GroupByCategory(quests, LogCategory)
  table.sort(result.categories, CompareCategories)
  for _, c in ipairs(result.categories) do
    if K.KIND_LABEL[c.kind] then
      table.sort(c.quests, function(a, b) return (a.level or 0) < (b.level or 0) end)
    end
  end
  return result
end

-- Shared with the next files.
ns.Analyze, ns.GetItemInfoCompat, ns.IdKind, ns.LogKind = Analyze, GetItemInfoCompat, IdKind, LogKind
ns.QuestCategory, ns.QuestKind, ns.RemainingObjectives = QuestCategory, QuestKind, RemainingObjectives
ns.KindTitle, ns.SetKinds = KindTitle, SetKinds
ns.CompareCategories, ns.GroupByCategory = CompareCategories, GroupByCategory
ns.IdCategory, ns.LogCategory = IdCategory, LogCategory
