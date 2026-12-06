-- Forever Quest Planner: custom Roadbook: quests chosen by the player, fastest route to do them all.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local AreaName, DBXP, Geo, GiverText, IsCompleted = ns.AreaName, ns.DBXP, ns.Geo, ns.GiverText, ns.IsCompleted
local IsInLog, K = ns.IsInLog, ns.K
local L, PlayerPos, Print, QDB, QGet = ns.L, ns.PlayerPos, ns.Print, ns.QDB, ns.QGet
local RouteSolver = ns.RouteSolver
local QuestTargets = ns.QuestTargets
local RemainingTargets, Settings, QuestPrereqs, Color = ns.RemainingTargets, ns.Settings, ns.QuestPrereqs, ns.Color
local PlayerFaction, QuestDoubts, State, PlayerBits = ns.PlayerFaction, ns.QuestDoubts, ns.State, ns.PlayerBits
local QuestAllowed = ns.QuestAllowed
local Analyze, IsClassMeta, IsProfMeta, LogById = ns.Analyze, ns.IsClassMeta, ns.IsProfMeta, ns.LogById
local LogQuests = ns.LogQuests
local QuestCategory, QuestMeta = ns.QuestCategory, ns.QuestMeta
local KindTitle, QuestKind, SetKinds = ns.KindTitle, ns.QuestKind, ns.SetKinds

K.DUNGEON_TIME = 60       -- minutes spent inside a dungeon (setting)
K.MAX_PREREQ_DEPTH = 15   -- safety: prerequisite chain added with a quest
K.DUNGEON_ICON = "|TInterface\\Icons\\INV_Misc_Key_03:14:14|t"

---------------------------------------------------------------------------
-- Quest list and mode (saved per character)
---------------------------------------------------------------------------
function Geo.CustomRec()
  local st = Settings()
  st.custom = st.custom or {}
  st.custom.list = st.custom.list or {}
  return st.custom
end

-- Service shortcut (vendor, repair, class trainer) waiting to be done: the NPC chosen, first step of
-- the Roadbook until done. Saved per character: { kind, id, name, p }.
function Geo.ServicePending()
  return Settings().service
end

function Geo.ServiceSet(e)
  Settings().service = e and { kind = e.kind, id = e.id, name = e.name, p = Geo.CopyPoint(e.p) } or nil
end

function Geo.ServiceClear()
  Geo.ServiceSet(nil)
end

-- Game step of the pending service, or nil.
function Geo.ServiceStep()
  local sv = Geo.ServicePending()
  if not (sv and sv.p) then return nil end
  local title = sv.kind
  for _, def in ipairs(K.SERVICES) do if def.key == sv.kind then title = def.title end end
  return { kind = "service", p = Geo.CopyPoint(sv.p), work = K.SERVICE_TIME,
    task = { title = title .. (sv.name or "?"), npc = sv.name, npcId = sv.id, service = sv.kind, xp = 0 } }
end

function Geo.CustomIndex(id)
  for i, e in ipairs(Geo.CustomRec().list) do
    if e.id == id then return i end
  end
  return nil
end

function Geo.InCustom(id)
  return id ~= nil and Geo.CustomIndex(id) ~= nil
end

-- Quests of the list, without the ones turned in meanwhile (removed from the list).
function Geo.CustomList()
  local rec = Geo.CustomRec()
  local out = {}
  for _, e in ipairs(rec.list) do
    if not IsCompleted(e.id) then out[#out + 1] = e end
  end
  rec.list = out
  return out
end

-- Quest that the character's class and race can do.
function Geo.ForPlayer(id)
  return QuestAllowed(id, PlayerBits())
end

-- Prerequisite quests still to turn in (QuestieDB), the first ones of the chain first.
function Geo.MissingPrereqs(id, out, seen, depth)
  out, seen, depth = out or {}, seen or { [id] = true }, depth or 0
  if depth > K.MAX_PREREQ_DEPTH then return out end
  local function add(q)
    seen[q] = true
    Geo.MissingPrereqs(q, out, seen, depth + 1)
    out[#out + 1] = q
  end
  local group, single = QuestPrereqs(id)
  for _, p in ipairs(group) do
    if not (IsCompleted(p) or seen[p]) then add(p) end
  end
  if #single > 0 then
    local ok = false
    for _, p in ipairs(single) do
      if IsCompleted(p) or seen[p] then ok = true break end
    end
    if not ok then
      -- One of them is enough: the one in the quest log, else the one already in the list, else the first
      -- one for your class and race.
      local pick
      for _, p in ipairs(single) do if IsInLog(p) then pick = p break end end
      if not pick then
        for _, p in ipairs(single) do if Geo.InCustom(p) then pick = p break end end
      end
      if not pick then
        for _, p in ipairs(single) do if Geo.ForPlayer(p) then pick = p break end end
      end
      add(pick or single[1])
    end
  end
  return out
end

function Geo.QuestLevelOf(id)
  local lvl = QGet(QDB.Quest, id, "questLevel")
  return (type(lvl) == "number" and lvl > 0) and lvl or nil
end

-- The only place that puts quests into the list: the new list replaces the old one. A quest that is new in
-- it and whose QuestieDB data contradict each other (QuestDoubts) is announced, once for everything added
-- by the same action (one quest and its prerequisites, "Add all", a chain).
-- silent: no announcement (lists rebuilt, not added to).
function Geo.CustomSetList(list, silent)
  local rec = Geo.CustomRec()
  if not silent then
    local old = {}
    for _, e in ipairs(rec.list) do old[e.id] = true end
    local faction = PlayerFaction()
    for _, e in ipairs(list) do
      local why = not old[e.id] and QuestDoubts(e.id, faction)
      if why then
        Geo.doubtPending = Geo.doubtPending or {}
        Geo.doubtPending[#Geo.doubtPending + 1] = (e.title or QGet(QDB.Quest, e.id, "name") or ("#" .. e.id)) ..
          " (" .. table.concat(why, " ; ") .. ")"
      end
    end
    if Geo.doubtPending and not Geo.doubtScheduled then
      Geo.doubtScheduled = true
      C_Timer.After(0, function()
        local pending = Geo.doubtPending
        Geo.doubtPending, Geo.doubtScheduled = nil, nil
        if pending then
          Print(Color(K.DESC and K.DESC.warn or "ffb060",
            L["Warning: the QuestieDB data of these quests contradict each other: "]) ..
            table.concat(pending, " | "))
        end
      end)
    end
  end
  rec.list = list
end

-- Adds a quest (and the prerequisites it still needs) to the custom Roadbook.
-- quiet: no message and no update (adding in bulk). Returns true, number of prerequisites added.
function Geo.CustomAdd(id, title, level, quiet)
  if not id or Geo.InCustom(id) then return false, 0 end
  title = title or QGet(QDB.Quest, id, "name") or ("#" .. id)
  if IsCompleted(id) then
    if not quiet then Print(L["Quest already done: "] .. title) end
    return false, 0
  end
  local list, pre = {}, 0
  for _, e in ipairs(Geo.CustomRec().list) do list[#list + 1] = e end
  local added = {}
  for _, p in ipairs(Geo.MissingPrereqs(id)) do
    if not Geo.InCustom(p) and not added[p] then
      added[p] = true
      list[#list + 1] = { id = p, title = QGet(QDB.Quest, p, "name") or ("#" .. p), level = Geo.QuestLevelOf(p),
        pre = id }
      pre = pre + 1
    end
  end
  list[#list + 1] = { id = id, title = title, level = level or Geo.QuestLevelOf(id) }
  Geo.CustomSetList(list)
  Geo.Trace("list", "added " .. id .. " " .. title .. (pre > 0 and (" (+" .. pre .. " prerequisite)") or ""))
  if quiet then return true, pre end
  Print(L["Added to the Roadbook list: "] .. title ..
    (pre > 0 and string.format(L[" (+%d prerequisite quest(s))"], pre) or ""))
  if not Geo.ForPlayer(id) then Print(L["Warning: this quest is not for your class or race."]) end
  Geo.CustomChanged()
  return true, pre
end

-- Adds every quest of a list ({ id, title, level }) with a single message and a single update.
function Geo.CustomAddList(list)
  local added, pre = 0, 0
  for _, q in ipairs(list) do
    local ok, p = Geo.CustomAdd(q.id, q.title, q.level, true)
    if ok then added, pre = added + 1, pre + p end
  end
  Print(string.format(L["%d quest(s) added to the Roadbook list"], added) ..
    (pre > 0 and string.format(L[" (+%d prerequisite quest(s))"], pre) or ""))
  if added > 0 then Geo.CustomChanged() end
end

-- Prerequisite p still needed by the quest id.
function Geo.NeedsPrereq(id, p)
  for _, q in ipairs(Geo.MissingPrereqs(id)) do
    if q == p then return true end
  end
  return false
end

-- Removes a quest, and the prerequisites that were only added for it.
-- quiet: no message and no update (removing in bulk). Returns true, number of prerequisites removed.
function Geo.CustomRemove(id, quiet)
  local i = Geo.CustomIndex(id)
  if not i then return false, 0 end
  local rec = Geo.CustomRec()
  local e = table.remove(rec.list, i)
  Geo.ForgetDismissedPlaces(id)
  Geo.Trace("list", "removed " .. tostring(id) .. " " .. tostring(e.title))
  local removed, again = 0, true
  while again do
    again = false
    for j = #rec.list, 1, -1 do
      local o = rec.list[j]
      if o.pre and not Geo.InCustom(o.pre) then
        local by
        for _, x in ipairs(rec.list) do
          if x ~= o and Geo.NeedsPrereq(x.id, o.id) then by = x.id break end
        end
        if by then
          o.pre = by
        else
          table.remove(rec.list, j)
          removed, again = removed + 1, true
        end
      end
    end
  end
  if quiet then return true, removed end
  Print(L["Removed from the Roadbook list: "] .. (e.title or tostring(id)) ..
    (removed > 0 and string.format(L[" (and %d prerequisite quest(s))"], removed) or ""))
  Geo.CustomChanged()
  return true, removed
end

-- A quest can be withdrawn: taken out of the list until the player says what to do with it (abandoned
-- quest, Roadbook.lua), so that no computation meanwhile plans it. Geo.withdrawal, while a record is
-- pending: { pending = { [record] = true }, order = ids as the list had them before every withdrawal,
-- to put the quests back at their place whatever the order of the answers }.
local function MergeOrder(order, list)
  local function position(id)
    for i, o in ipairs(order) do
      if o == id then return i end
    end
  end
  for i, e in ipairs(list) do
    if not position(e.id) then
      table.insert(order, i == 1 and 1 or position(list[i - 1].id) + 1, e.id)
    end
  end
end

-- Returns the record Geo.CustomRestore puts back, nil when the quest is not in the list. Its entries:
-- the ones that left with it (prerequisites added only for it) or became another quest's prerequisite.
function Geo.CustomWithdraw(id)
  if not Geo.InCustom(id) then return nil end
  local w = Geo.withdrawal or { pending = {}, order = {} }
  Geo.withdrawal = w
  local before = {}
  for i, e in ipairs(Geo.CustomRec().list) do before[i] = { e = e, pre = e.pre } end
  MergeOrder(w.order, Geo.CustomRec().list)
  Geo.CustomRemove(id, true)
  local record = {}
  for _, b in ipairs(before) do
    if not Geo.InCustom(b.e.id) or b.e.pre ~= b.pre then
      record[#record + 1] = { e = b.e, old = b.pre, new = b.e.pre }
    end
  end
  w.pending[record] = true
  return record
end

-- The record is settled: its quest stays out of the list.
function Geo.CustomForget(record)
  local w = Geo.withdrawal
  if not (w and record) then return end
  w.pending[record] = nil
  if not next(w.pending) then Geo.withdrawal = nil end
end

-- The quest back in the list, with what left or changed with it; the other changes made since stay.
function Geo.CustomRestore(record)
  local w = Geo.withdrawal
  if not (w and w.pending[record]) then return end
  local rank = {}
  for i, id in ipairs(w.order) do rank[id] = i end
  for _, r in ipairs(record) do
    local list = {}
    for i, e in ipairs(Geo.CustomRec().list) do list[i] = e end
    local i = Geo.CustomIndex(r.e.id)
    if i then
      if list[i].pre == r.new then list[i].pre = r.old end
    else
      local at = #list + 1
      for j, e in ipairs(list) do
        if rank[e.id] and rank[e.id] > rank[r.e.id] then at = j break end
      end
      r.e.pre = r.old
      table.insert(list, at, r.e)
      Geo.CustomSetList(list, true)
      Geo.Trace("list", "restored " .. tostring(r.e.id) .. " " .. tostring(r.e.title))
    end
  end
  Geo.CustomForget(record)
end

function Geo.CustomRemoveList(list)
  local n, extra = 0, 0
  for _, q in ipairs(list) do
    local ok, r = Geo.CustomRemove(q.id, true)
    if ok then n, extra = n + 1, extra + r end
  end
  Print(string.format(L["%d quest(s) removed from the Roadbook list"], n) ..
    (extra > 0 and string.format(L[" (and %d prerequisite quest(s))"], extra) or ""))
  if n > 0 then Geo.CustomChanged() end
end

---------------------------------------------------------------------------
-- Quest chains: a quest and all its follow-ups
---------------------------------------------------------------------------
K.MAX_CHAIN = 40 -- safety: follow-ups walked

-- Follow-ups of a quest (recursively, in the order of the chain), the ones for the character's class and
-- race and not turned in yet. Of quests that exclude each other, only the first is kept.
-- Returns { { id, title, level, reqLevel } }.
function Geo.ChainQuests(id)
  Geo.chainCache = Geo.chainCache or {}
  local raw = Geo.chainCache[id]
  if not raw then
    raw = {}
    local m = ns.QuestMeta(id)
    if m then
      local seen, queue, i = { [id] = true }, {}, 1
      local function push(c)
        local nm = ns.QuestMeta(c)
        if nm then
          for _, q in ipairs(ns.NextQuests(nm)) do
            if not seen[q] then
              seen[q] = true
              queue[#queue + 1] = q
            end
          end
        end
      end
      push(id)
      while i <= #queue and i <= K.MAX_CHAIN do
        raw[#raw + 1] = queue[i]
        push(queue[i])
        i = i + 1
      end
    end
    Geo.chainCache[id] = raw
  end
  local out, taken = {}, {}
  for _, q in ipairs(raw) do
    local ok = not IsCompleted(q) and Geo.ForPlayer(q)
    if ok then
      local excl = QGet(QDB.Quest, q, "exclusiveTo")
      if type(excl) == "table" then
        for _, x in ipairs(excl) do
          if taken[x] or IsCompleted(x) or Geo.InCustom(x) then ok = false break end
        end
      end
    end
    if ok then
      taken[q] = true
      out[#out + 1] = { id = q, title = QGet(QDB.Quest, q, "name") or ("#" .. q), level = Geo.QuestLevelOf(q),
        reqLevel = QGet(QDB.Quest, q, "requiredLevel") or 0 }
    end
  end
  return out
end

-- Can the quests ids (with their prerequisites) be added to the list: can the XP of the quests of the
-- list reach the levels they require? Returns nil, or { id, need, reach } for the first quest blocked.
function Geo.ChainLevelCheck(ids)
  local set, order = {}, {}
  local function add(q)
    if not set[q] and not IsCompleted(q) then
      set[q] = true
      order[#order + 1] = q
    end
  end
  for _, e in ipairs(Geo.CustomList()) do add(e.id) end
  for _, q in ipairs(ids) do
    for _, p in ipairs(Geo.MissingPrereqs(q)) do add(p) end
    add(q)
  end
  local quests = {}
  for _, q in ipairs(order) do
    local all, any = QuestPrereqs(q)
    local pres, anyPres, met = {}, {}, false
    for _, p in ipairs(all) do if set[p] and p ~= q then pres[#pres + 1] = p end end
    for _, p in ipairs(any) do
      if IsCompleted(p) then met = true
      elseif set[p] and p ~= q then anyPres[#anyPres + 1] = p end
    end
    local row = QDB.xp and QDB.xp[q]
    quests[q] = { qLevel = row and row[1], baseXP = row and row[2], reqLevel = QGet(QDB.Quest, q, "requiredLevel") or 0,
      prereq = { all = pres, any = not met and anyPres or {} }, inLog = IsInLog(q) }
  end
  local reach = RouteSolver.Plan.LevelReach({ player = { level = UnitLevel("player"), xp = UnitXP("player"),
    xpMax = UnitXPMax("player"), maxLevel = Geo.MaxLevel() }, xpTable = Geo.XPNeededTable(), quests = quests })
  for _, q in ipairs(order) do
    local need = quests[q].reqLevel
    if not quests[q].inLog and need > reach[q] then return { id = q, need = need, reach = reach[q] } end
  end
  return nil
end

-- Adds a quest and all its follow-ups, unless the levels they require cannot be reached with the
-- quests of the list (nothing is added then).
function Geo.CustomAddChain(id, title, level)
  local chain = Geo.ChainQuests(id)
  local ids = { id }
  for _, c in ipairs(chain) do ids[#ids + 1] = c.id end
  local bad = Geo.ChainLevelCheck(ids)
  if bad then
    Print(string.format(L["Chain refused: \"%s\" requires level %d, the quests of the list only reach level %d."],
      QGet(QDB.Quest, bad.id, "name") or ("#" .. bad.id), bad.need, bad.reach))
    return false
  end
  local added, pre = 0, 0
  local ok, p = Geo.CustomAdd(id, title, level, true)
  if ok then added, pre = added + 1, pre + p end
  for _, c in ipairs(chain) do
    ok, p = Geo.CustomAdd(c.id, c.title, c.level, true)
    if ok then added, pre = added + 1, pre + p end
  end
  Print(string.format(L["%d quest(s) of the chain added to the Roadbook list"], added) ..
    (pre > 0 and string.format(L[" (+%d prerequisite quest(s))"], pre) or ""))
  if added > 0 then Geo.CustomChanged() end
  return added > 0
end

function Geo.CustomRemoveChain(id)
  local list = { { id = id } }
  for _, c in ipairs(Geo.ChainQuests(id)) do list[#list + 1] = { id = c.id } end
  Geo.CustomRemoveList(list)
end

-- The list cannot change while the Roadbook is computed (the computation would be on a list that no
-- longer exists): the user's changes are refused with a message. Returns true when locked.
function Geo.ListLocked()
  if not State.computing then return false end
  Print(L["The Roadbook is being computed: its list can be changed when it is ready."])
  return true
end

-- List changed: the Roadbook is computed again (grouped when several quests are added in a row), its
-- steps done and its tracking kept (tracked or not); empty list: the steps to come
-- are removed and its tracking stops, the steps done stay (only "Empty" empties them).
function Geo.CustomChanged()
  State.customToken = (State.customToken or 0) + 1
  local token = State.customToken
  if #Geo.CustomList() == 0 then
    State.customUnplanned = nil
    State.computePending = nil
    Geo.ServiceClear()
    if ns.CP then ns.CP.TrackOff(true) end
    if not Geo.KeepOnlyDone() then Geo.ClearFrozen() end
  else
    C_Timer.After(0.6, function()
      if token == State.customToken and ns.CP then ns.CP.Recompute(true) end
    end)
  end
  ns.Refresh()
  Geo.SyncQuestLogButton()
end

---------------------------------------------------------------------------
-- Planning: fastest route to do every quest of the list
---------------------------------------------------------------------------
-- Task of the list: pick-up (if not in the log yet), remaining objectives, turn-in.
function Geo.CustomTask(e, plevel, logById)
  local q = logById[e.id]
  local t = QuestTargets(e.id)
  if #t.finish == 0 then return nil, L["turn-in NPC not located"] end
  local task = { id = e.id, title = (q and q.title) or e.title, level = (q and q.level) or e.level, targets = t,
    custom = true }
  if q then
    if q.failed then return nil, L["failed: abandon it and pick it up again"] end
    task.kind = q.complete and "turnin" or "do"
    task.xp = q.xp or DBXP(e.id, plevel) or 0
    task.remaining = {}
    if not q.complete then
      local unmatched
      task.remaining, unmatched = RemainingTargets(q, t)
      if unmatched > 0 then
        -- Nothing left to do at known places: the quest is not done, so it is not offered for turn-in.
        if #task.remaining == 0 then return nil, L["an objective is not located"] end
        task.warn = L["an objective is not located"]
      end
    end
  else
    if #t.start == 0 then return nil, L["quest giver not located"] end
    task.kind = "take"
    task.xp = DBXP(e.id, plevel) or 0
    task.remaining = RemainingTargets(nil, t)
    if (t.missing or 0) > 0 then task.warn = L["an objective is not located"] end
    local req = QGet(QDB.Quest, e.id, "requiredLevel") or 0
    if req > plevel then task.reqLevel = req end
    task.starter = GiverText(QGet(QDB.Quest, e.id, "startedBy"))
  end
  -- Profession level too low: the turn-in waits for it (the steps before it stay planned).
  local need = Geo.SkillNeed(e.id, q)
  if need then
    if q and q.complete then return nil, Geo.SkillNeedText(need) end
    task.skillNeed = need -- a step "raise the skill" comes before the turn-in (Geo.QuestFacts)
  end
  return task
end

function Geo.FlightMasterStep(fm)
  return { kind = "fm", p = fm.p, work = K.OVERHEAD / 2,
    fmHub = { id = fm.id, node = fm.node, name = AreaName(fm.p.area) or fm.name, p = fm.p },
    task = { title = L["Activate the flight path of "] .. (AreaName(fm.p.area) or fm.name), npc = fm.name, xp = 0,
      fm = true } }
end

-- Title of a dungeon visit: the kinds its quests (steps) show, a dungeon when none has one, and its place.
function Geo.VisitTitle(steps, instance)
  local quests = {}
  for _, st in ipairs(steps) do
    if st.task and st.task.id then
      local kind, _, tagged = QuestKind(st.task.id)
      quests[#quests + 1] = { kind = kind, tagged = tagged }
    end
  end
  local kinds = SetKinds(quests)
  return KindTitle(#kinds > 0 and kinds or { "dungeon" }, instance)
end

-- Identity of a step of the plan or of the saved route (Geo.MakeStepKey); nil for a step saved by 0.1.1, which
-- matches no request until the Roadbook is computed again.
function Geo.StepKey(st)
  return st.key
end

-- Keeps in chosen (a set of steps) the ones that can be done with the other chosen ones alone: every
-- step before them (pred) and every step glued to them (links) chosen too.
function Geo.StepsReachable(chosen, pred, links)
  local changed = true
  while changed do
    changed = false
    for s in pairs(chosen) do
      local ok = true
      for _, p in ipairs(pred[s] or {}) do if not chosen[p] then ok = false end end
      for _, g in ipairs(links[s] or {}) do if not chosen[g] then ok = false end end
      if not ok then
        chosen[s] = nil -- (removing the key being visited: allowed by next)
        changed = true
      end
    end
  end
end

-- Steps on the spot first (CP.NearbyCheck, spec 003 FR-041): near = { keys = Geo.StepKey of the steps wanted
-- first, city = uiMapID of the city the player is in, or nil }; P: the facts prepared (Plan.Prepare), whose
-- order rules (P.rules) are the only ones. The placed steps wanted (a visit: one of its members) that can be
-- done with the other wanted ones alone (Geo.StepsReachable; a glued chain whole) come before every other step
-- (outside the city if any) but the pending service. Returns those rules as { key before, key after } pairs.
function Geo.ApplyNearFirst(P, near)
  local R, placed = P.rules, P.placed
  local chosen, pred, links = {}, {}, {}
  local function keys(s)
    local out = {}
    for _, m in ipairs(s.members or { s }) do out[#out + 1] = m.key end
    return out
  end
  for _, s in ipairs(placed) do
    for _, k in ipairs(keys(s)) do
      if near.keys[k] and s.kind ~= "service" then chosen[s] = true end
    end
    pred[s] = {}
    for _, c in ipairs(R.pred[s.ci] or {}) do table.insert(pred[s], placed[c]) end
  end
  for ci, takes in pairs(R.glue) do
    for _, t in ipairs(takes) do
      local a, b = placed[ci], placed[t]
      links[a], links[b] = links[a] or {}, links[b] or {}
      table.insert(links[a], b)
      table.insert(links[b], a)
    end
  end
  Geo.StepsReachable(chosen, pred, links)
  local first, rules = {}, {}
  for _, s in ipairs(placed) do
    if chosen[s] then first[#first + 1] = s end
  end
  for _, t in ipairs(placed) do
    local p = t.points and t.points[1]
    if not chosen[t] and t.kind ~= "service" and p and not (near.city and Geo.ZoneIdAt(p) == near.city) then
      for _, s in ipairs(first) do
        for _, a in ipairs(keys(s)) do
          for _, b in ipairs(keys(t)) do rules[#rules + 1] = { a, b } end
        end
      end
    end
  end
  return rules
end

-- Fastest route doing every quest of the list (solver, spec 004): order rules, required levels, dungeon
-- visits, teleports, binds and flight paths activated on the way; the quests it cannot plan left out with
-- their reason. On failure: nil, error, and { noPosition = true } when the position is unknown.
function Geo.PlanCustom(opts)
  local pos = PlayerPos()
  if not pos then
    return nil, L["Unknown position (in an instance or map unavailable)."], { noPosition = true }
  end
  local facts, err, unplanned, cp = Geo.Facts(pos, opts)
  State.customUnplanned = cp and cp.unplanned or unplanned or {}
  if not facts then return nil, err end
  local route, info = Geo.ListRoute(facts, Geo.Solve(facts), cp)
  return route, nil, info
end

-- Why the solver left a quest out (Result leftOut: { id, code, args }, contracts/route-solver.md).
function Geo.LeftOutText(l, facts)
  local a = l.args or {}
  local function title(id)
    local q = facts.quests[id]
    return q and q.title or ("#" .. tostring(id))
  end
  if l.code == "level" then return string.format(L["level %d required to pick up (at most %d reached)"], a[1], a[2]) end
  if l.code == "needs" then return string.format(L["needs %s"], title(a[1])) end
  if l.code == "excluded" then return string.format(L["excluded by %s"], title(a[1])) end
  return L["order rules cannot be met"]
end

-- Game route of the solver's Result `out` for the list cp (Geo.CustomPlanSteps): the quests left out added to
-- the ones not planned, with their reason; a quest whose order rule was dropped warned (orderWarn); dungeon
-- visits and flight paths activated counted.
function Geo.ListRoute(facts, out, cp)
  local tasks, unplanned = {}, {}
  for _, task in ipairs(cp.tasks) do tasks[task.id] = task end
  for _, u in ipairs(cp.unplanned or {}) do unplanned[#unplanned + 1] = u end
  for _, l in ipairs(out.leftOut) do
    unplanned[#unplanned + 1] = { id = l.id, title = tasks[l.id] and tasks[l.id].title,
      reason = Geo.LeftOutText(l, facts) }
  end
  for _, w in ipairs(out.warnings) do
    if w.code == "order" and tasks[w.id] then tasks[w.id].orderWarn = true end
  end
  State.customUnplanned = unplanned
  local route, info = Geo.FromSolver(facts, out, tasks)
  local discovered, dungeons = 0, 0
  for _, st in ipairs(route) do
    if st.kind == "fm" then discovered = discovered + 1 end
    if st.kind == "dungeon" then dungeons = dungeons + 1 end
  end
  info.custom, info.dungeons, info.discovered = true, dungeons, discovered
  info.kept = out.kept
  info.skipped, info.unplanned = #unplanned, unplanned
  Geo.TraceService(route)
  return route, info
end

-- Trace of the plan of a service shortcut: the steps up to the service step (transports, teleports,
-- flight paths activated on the way), each with its time since the start.
function Geo.TraceService(route)
  local sv = Geo.ServicePending()
  if not sv then return end
  local parts = {}
  for i = 2, #route do
    local st = route[i]
    parts[#parts + 1] = string.format("%s %s @%ds", tostring(st.kind), tostring(st.task and st.task.title or "?"),
      st.at or 0)
    if st.kind == "service" then break end
  end
  local p = route[1].p or {}
  Geo.Trace("service", string.format("%s -> %s; start c%s %d,%d; known flight paths %d; steps: %s", tostring(sv.kind),
    tostring(sv.name), tostring(p.c), p.x or 0, p.y or 0, ns.TaxiCount and ns.TaxiCount() or -1, table.concat(parts,
      " | ")))
end

---------------------------------------------------------------------------
-- The list's quests as the Roadbook tab shows them: facts and categories
---------------------------------------------------------------------------
-- Category of a quest of the list, as in the Quest log tab (byLog: category of the quests of the log,
-- from Analyze): "done" (turned in), "turnin", "zone" (name), "dungeon" / "raid" / "pvp" (place),
-- "later" (level too high). A quest not in the log: its kind, Professions / Class, the zone of its
-- quest giver.
function Geo.ListCategory(it, byLog, plevel)
  if IsCompleted(it.id) then return "done" end
  local c = byLog[it.id]
  if c then return c.kind, c.name end
  local sort = QGet(QDB.Quest, it.id, "zoneOrSort") or 0
  local m = QuestMeta(it.id)
  local level = it.level or Geo.QuestLevelOf(it.id) or 0
  local questKind, place = QuestKind(it.id)
  local kind, name = QuestCategory(questKind, place, level, plevel, m and IsProfMeta(m), m and IsClassMeta(m))
  if kind == "later" or name then return kind, name end
  local zone = sort > 0 and AreaName(sort) or nil
  if not zone then
    local _, starterZone = GiverText(QGet(QDB.Quest, it.id, "startedBy"))
    zone = starterZone
  end
  return "zone", zone or L["No zone"]
end

-- The quests of the Roadbook (fz, or nil) and of the list: those of the route in its order, then the
-- others of the list. Each: { id, title, level, order, unplanned, reason (why it cannot be planned),
-- done, log (captured quest, or nil), reqLevel (when above yours), prereqOf (title of the quest it
-- was added for), kind (dungeon, raid, PvP) and kindPlace, doubts, forPlayer }.
function Geo.RoadbookQuests(fz)
  local quests, seen = {}, {}
  local function add(id, title, level, unplanned)
    if not id or seen[id] then return end
    seen[id] = true
    quests[#quests + 1] = { id = id, title = title, level = level, unplanned = unplanned, order = #quests + 1 }
  end
  local route = fz and fz.route or {}
  for i = 2, #route do
    local st = route[i]
    local tasks = st.kind == "dungeon" and (st.task.members or {}) or { st }
    for _, m in ipairs(tasks) do
      if m.task then add(m.task.id, m.task.title, m.task.level) end
    end
  end
  local list, entry, why = Geo.CustomList(), {}, {}
  for _, it in ipairs(list) do entry[it.id] = it end
  for _, u in ipairs((fz and fz.info.unplanned) or State.customUnplanned or {}) do why[u.id] = u.reason end
  for _, it in ipairs(list) do add(it.id, it.title, it.level, fz ~= nil or why[it.id] ~= nil) end
  local logById, plevel = LogById(), UnitLevel("player")
  for _, it in ipairs(quests) do
    it.reason = why[it.id]
    it.log = logById[it.id]
    it.done = IsCompleted(it.id)
    local req = not it.log and not it.done and QGet(QDB.Quest, it.id, "requiredLevel")
    if type(req) == "number" and req > plevel then it.reqLevel = req end
    local en = entry[it.id]
    it.listed = en ~= nil -- false: kept for its steps done, out of the list
    if en and en.pre then
      local by = entry[en.pre]
      it.prereqOf = (by and by.title) or ("#" .. en.pre)
    end
    it.kind, it.kindPlace = QuestKind(it.id)
    it.doubts = QuestDoubts(it.id, PlayerFaction())
    it.forPlayer = Geo.ForPlayer(it.id)
  end
  return quests
end

-- Those quests in the categories of the Quest log tab with "Turned in" first: turned in, to turn in,
-- zones (2 quests or more, the biggest first), dungeons, single quests, level too high. In a category:
-- the quests of the log in its order, then the others by level (a dungeon: by level).
-- Returns { { kind, name, key, quests } }, the empty categories left out.
function Geo.RoadbookCategories(quests)
  -- Categories of the log (Analyze), and the order of its quests.
  local a = Analyze()
  local byLog, logIndex = {}, {}
  for i, q in ipairs(LogQuests()) do logIndex[q.id] = i end
  for _, q in ipairs(a.turnIn) do byLog[q.id] = { kind = "turnin" } end
  for _, g in ipairs(a.groups) do
    for _, q in ipairs(g.quests) do byLog[q.id] = { kind = "zone", name = g.name } end
  end
  for _, g in ipairs(a.instances) do
    for _, q in ipairs(g.quests) do byLog[q.id] = { kind = g.kind, name = g.name } end
  end
  for _, q in ipairs(a.later) do byLog[q.id] = { kind = "later" } end
  local cats, byKey = {}, {}
  local function cat(kind, name)
    local key = kind .. ":" .. (name or "")
    if not byKey[key] then
      byKey[key] = { kind = kind, name = name, key = key, quests = {} }
      cats[#cats + 1] = byKey[key]
    end
    return byKey[key]
  end
  local plevel = UnitLevel("player")
  for _, it in ipairs(quests) do
    local kind, name = Geo.ListCategory(it, byLog, plevel)
    table.insert(cat(kind, name).quests, it)
  end
  -- Zones of a single quest: "Doable single quests", as in the log.
  local singles = cat("singles")
  for _, c in ipairs(cats) do
    if c.kind == "zone" and #c.quests < 2 then
      for _, it in ipairs(c.quests) do table.insert(singles.quests, it) end
      c.quests = {}
    end
  end
  local RANK = { done = 1, turnin = 2, zone = 3, dungeon = 4, raid = 4, pvp = 4, singles = 5, later = 6 }
  table.sort(cats, function(x, y)
    if RANK[x.kind] ~= RANK[y.kind] then return RANK[x.kind] < RANK[y.kind] end
    if #x.quests ~= #y.quests then return #x.quests > #y.quests end
    return tostring(x.name) < tostring(y.name)
  end)
  local function ByLevel(x, y)
    if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) < (y.level or 0) end
    return x.order < y.order
  end
  local out = {}
  for _, c in ipairs(cats) do
    if #c.quests > 0 then
      if c.kind == "dungeon" then
        table.sort(c.quests, ByLevel)
      elseif c.kind ~= "done" then -- turned in: in route order
        table.sort(c.quests, function(x, y)
          local lx, ly = logIndex[x.id], logIndex[y.id]
          if lx and ly then return lx < ly end
          if lx or ly then return lx ~= nil end
          return ByLevel(x, y)
        end)
      end
      out[#out + 1] = c
    end
  end
  return out
end

