-- Forever Quest Planner: Roadbook: transport stops, hearthstone and class teleports, planning with the solver (PlanXP).
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local AreaName, Dist, Geo, K, L, Print = ns.AreaName, ns.Dist, ns.Geo, ns.K, ns.L, ns.Print
local Settings, LearnedData, LearnedChar, RouteSolver = ns.Settings, ns.LearnedData, ns.LearnedChar, ns.RouteSolver
local TaxiCount, WorldPos = ns.TaxiCount, ns.WorldPos
local State, Trace = ns.State, ns.Trace

---------------------------------------------------------------------------
-- Roadbook entries of the session trace (Trace.lua): the changes of the Roadbook (plan saved or emptied,
-- step marked, focus, list), to find out how a step got its state; `st`: the step concerned, named by its key
-- and by its index in the saved plan, as the `plan` entries number it (travel steps have no key).
-- Off by default (/fqp trace on).
---------------------------------------------------------------------------
function Geo.Trace(kind, text, st)
  if not Trace.On() then return end
  local index
  local fz = st and Geo.Frozen()
  if fz then
    for i = 2, #fz.route do
      if fz.route[i] == st then index = i - 1 break end
    end
  end
  Trace.Add("rb", { k = kind, step = st and st.key, i = index, text = text ~= nil and tostring(text) or nil },
    { "k", "step", "i", "text" })
end

-- One step in a few words: kind, quest, objective and count, state.
function Geo.StepTrace(s)
  local t = s.task or {}
  local r = s.r
  return tostring(s.kind) .. " " .. tostring(t.id or "-") .. " " .. tostring(t.title or "?")
    .. (r and r.tg and (" / " .. tostring(r.tg.name) .. " x" .. tostring(r.count)) or "")
    .. (s.done and " [done]" or "")
end

---------------------------------------------------------------------------
-- Transports: "take the flight / zeppelin / boat" step at the boarding point
---------------------------------------------------------------------------
-- World point (c, x, y) -> displayable/pinnable point (zone map + 0-100 coordinates).
function Geo.MapPoint(w)
  if w.ui or w.area then return w end
  if not (C_Map.GetMapPosFromWorldPos and CreateVector2D) then return w end
  local vec = CreateVector2D(w.x, w.y)
  local ok, ui, mp = pcall(C_Map.GetMapPosFromWorldPos, w.c, vec)
  if not (ok and ui and mp) then return w end
  local mx, my = mp:GetXY()
  local zoneName
  if C_Map.GetMapInfoAtPosition then
    local okI, info = pcall(C_Map.GetMapInfoAtPosition, ui, mx, my)
    if okI and info and info.mapID and info.mapID ~= ui then
      local ok2, ui2, mp2 = pcall(C_Map.GetMapPosFromWorldPos, w.c, vec, info.mapID)
      if ok2 and ui2 and mp2 then ui, mx, my = ui2, mp2:GetXY() end
    end
    if okI and info then zoneName = info.name end
  end
  if not zoneName and C_Map.GetMapInfo then
    local okM, mi = pcall(C_Map.GetMapInfo, ui)
    zoneName = okM and mi and mi.name or nil
  end
  return { c = w.c, x = w.x, y = w.y, ui = ui, mx = mx * 100, my = my * 100, zoneName = zoneName }
end

-- "Take the flight / zeppelin / boat" step of a boarding b (Plan.Legs: mode, from, to, fromName, toName),
-- planned at time `at`.
function Geo.TravelStep(b, at)
  local what = (b.mode == "flight" and L["Take the flight"]) or (L["Take the "] .. (K.MODE_NAME[b.mode] or b.mode))
  return { kind = "travel", p = Geo.MapPoint(b.from), work = 0, at = at,
    task = { title = what .. L[": "] .. (b.fromName or "?") .. " -> " .. (b.toName or "?"),
      mode = b.mode, from = b.fromName, dest = b.toName, destP = b.to, xp = 0, travel = true } }
end

-- Boarding steps of the transports taken from a to b on the network `net` of the world W: the way the
-- travel model costs (Plan.Legs).
function Geo.LegSteps(W, a, b, net, plevel, at)
  local out = {}
  for _, boarding in ipairs(RouteSolver.Plan.Legs(W, net, plevel, a, b)) do
    out[#out + 1] = Geo.TravelStep(boarding, at)
  end
  return out
end

-- Network usable on the leg arriving at route[i]: the known flight paths, plus the ones activated by
-- the earlier steps of the route.
function Geo.NetFor(route, i, speed)
  local known = {}
  for id in pairs((Geo.KnownNodes())) do known[id] = true end
  for k = 2, i - 1 do
    local h = route[k].fmHub
    local id = h and (h.node or Geo.NodeAt(h.p))
    if id then known[id] = true end
  end
  return Geo.Net(speed, known)
end

---------------------------------------------------------------------------
-- Hearthstone and class teleports: bind at an innkeeper, hearth back, Astral Recall, mage and
-- druid teleports, to save travel time
---------------------------------------------------------------------------
K.HEARTHSTONE = 6948
K.HEARTH_SPELL = 8690
K.HEARTH_TIME = 30      -- cast (10 s) + teleport
K.HEARTH_CD = 3600      -- hearthstone cooldown
K.HEARTH_MIN_GAIN = 120 -- minimum gain (s) to suggest hearthing
K.BIND_WORK = 20        -- talking to the innkeeper
K.INN_DETOUR = 500      -- maximum detour (m, as the crow flies) to go and bind
K.RECALL_TOLERANCE = 60 -- a cooldown that moved by more than this (s) changes the plan
K.TELEPORT_MAX_GAP = 1500 -- a place farther than this (m) from the default arrival is not the arrival
K.RECALL_BY_SPELL = {}
for _, e in ipairs(ns.RECALL_SPELLS) do K.RECALL_BY_SPELL[e.spell] = e end

-- Remembers the bind location (inn position) for this character.
-- A place reached (bind point, teleport arrival), as saved: with its map position.
local function StoredPoint(p)
  local mp = Geo.MapPoint({ c = p.c, x = p.x, y = p.y })
  return { c = p.c, x = p.x, y = p.y, area = p.area, mx = p.mx or mp.mx, my = p.my or mp.my,
    ui = (not p.area) and mp.ui or nil, zoneName = mp.zoneName }
end

function Geo.RecordBind(p)
  if not p then return end
  local stored = StoredPoint(p)
  stored.name = GetBindLocation and GetBindLocation() or nil
  LearnedChar().bind = stored
end

-- Zones (zone ids) with this name (value true), or containing the subzone with this name (value "sub").
function Geo.ZonesNamed(name)
  local zones = {}
  for id, parent in pairs(Geo.parent or {}) do
    if AreaName(id) == name then zones[parent] = "sub" end
  end
  for id in pairs(Geo.areaToUi or {}) do
    if AreaName(id) == name then zones[Geo.parent[id] or id] = Geo.parent[id] and "sub" or true end
  end
  return zones
end

function Geo.StartBind(name)
  for _, e in ipairs(ns.START_BINDS) do
    for _, a in ipairs(e.areas) do
      if AreaName(a) == name then return Geo.MapPoint({ c = e.c, x = e.x, y = e.y }) end
    end
  end
end

-- Estimated bind location from its name, from the most to the least precise: the starting area of
-- a race, the innkeeper of that zone, the center of the zone's innkeepers, the center of the zone.
-- A subzone name only gives its zone's innkeepers (the subzone of an innkeeper is not known):
-- the result is then approximate.
function Geo.GuessBind(name)
  if Geo.bindGuess and Geo.bindGuess.name == name then return Geo.bindGuess.p end
  local p = Geo.StartBind(name)
  local zones = Geo.ZonesNamed(name)
  local list, sub = {}, false
  for _, inn in ipairs(p and {} or Geo.Innkeepers()) do
    local a = inn.p.area
    local z = (AreaName(a) == name and true) or zones[a] or (Geo.parent[a] and zones[Geo.parent[a]])
    if z then
      list[#list + 1] = inn.p
      if z == "sub" then sub = true end
    end
  end
  -- (a starting area, found above, needs nothing more)
  if not p and #list == 1 then
    p = list[1]
    if sub then
      local q = {}
      for k, v in pairs(p) do q[k] = v end
      q.approx = true
      p = q
    end
  elseif not p and #list > 1 then
    local c, x, y, n = list[1].c, 0, 0, 0
    for _, q in ipairs(list) do
      if q.c == c then x, y, n = x + q.x, y + q.y, n + 1 end
    end
    p = Geo.MapPoint({ c = c, x = x / n, y = y / n })
    p.approx = true
  elseif not p then
    for zid in pairs(zones) do
      local w = WorldPos(zid, 50, 50)
      if w then
        p = w
        p.approx = true
        break
      end
    end
  end
  Geo.bindGuess = { name = name, p = p }
  return p
end

-- Current bind location: remembered position, otherwise estimated from the location name.
function Geo.CurrentBind()
  local name = GetBindLocation and GetBindLocation() or nil
  local st = LearnedChar().bind
  if st and (not name or st.name == name) then return st, name end
  if name then return Geo.GuessBind(name), name end
  return nil, name
end

-- Seconds left of a cooldown from the game's start and duration (0 = ready; a duration up to `min` is the
-- global cooldown). The game may hide them (secret values, in a fight): the end last read for `id` is used.
local cooldownEnds = {}
local function CooldownLeft(id, start, dur, min)
  local now = GetTime()
  if issecretvalue and (issecretvalue(start) or issecretvalue(dur)) then
    return math.max(0, (cooldownEnds[id] or 0) - now)
  end
  local finish = (start and dur and start > 0 and dur > min) and (start + dur) or 0
  cooldownEnds[id] = finish
  return math.max(0, finish - now)
end

-- Seconds until the hearthstone is ready (0 = ready), nil if there is no hearthstone.
function Geo.HearthReady()
  if Geo.ItemCount(K.HEARTHSTONE) == 0 then return nil end
  local cd = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not (cd and GetTime) then return 0 end
  local start, dur = cd(K.HEARTHSTONE)
  return CooldownLeft("hearth", start, dur, 0)
end

-- Spell name, icon and cooldown: the C_Spell API of recent clients (Forever's client no longer has
-- GetSpellInfo and the like), otherwise the former functions.
function Geo.SpellName(spell)
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
  if not name and GetSpellInfo then name = GetSpellInfo(spell) end
  return name
end

function Geo.SpellIcon(spell)
  local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)
  if not tex and GetSpellTexture then tex = GetSpellTexture(spell) end
  return tex
end

-- Seconds until a spell is ready (0 = ready); the global cooldown does not count.
function Geo.SpellReady(spell)
  if not GetTime then return 0 end
  local start, dur
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(spell)
    if type(info) == "table" then start, dur = info.startTime, info.duration end
  elseif GetSpellCooldown then
    start, dur = GetSpellCooldown(spell)
  end
  return CooldownLeft("spell" .. tostring(spell), start, dur, 1.5)
end

function Geo.SpellKnown(spell)
  if IsPlayerSpell and IsPlayerSpell(spell) then return true end
  return (IsSpellKnown and IsSpellKnown(spell)) and true or false
end

-- Arrival of a teleport spell: the place reached after its last cast, otherwise the default one.
function Geo.TeleportStore()
  return LearnedData().teleportArrivals
end

local teleportDests = {} -- spell -> arrival point, read once (Geo.TeleportDest)

-- Forgets them: an arrival was learned, or the spells changed.
function Geo.ForgetTeleportDests()
  teleportDests = {}
end

function Geo.RecordTeleport(spell, p)
  local e = K.RECALL_BY_SPELL[spell]
  if not (p and e and e.area) then return end
  -- Still before the loading screen (or somewhere else): not the arrival.
  local d = Dist(p, WorldPos(e.area, e.x, e.y) or {})
  if not d or d > K.TELEPORT_MAX_GAP then return end
  Geo.TeleportStore()[spell] = StoredPoint(p)
  Geo.ForgetTeleportDests()
end

function Geo.TeleportDest(e)
  local p = teleportDests[e.spell]
  if p then return p end
  p = Geo.TeleportStore()[e.spell]
  if not p then
    p = WorldPos(e.area, e.x, e.y)
    if p then p.approx = true end
  end
  teleportDests[e.spell] = p
  return p
end

-- Ways back usable by the Roadbook now, according to the options: the hearthstone (key "hearth"),
-- then the class spells known (key = spell id). Each one: { key, bind (to the bind point) or p,
-- cast, cd, ready (s until usable), charges (uses left, nil = unlimited), reagent (item id of the
-- charges, shared by the spells using it), spell, name }.
function Geo.RecallSources()
  local out = {}
  if not Settings().noHearth then
    local ready = Geo.HearthReady()
    if ready then
      out[#out + 1] = { key = "hearth", bind = true, cast = K.HEARTH_TIME, cd = K.HEARTH_CD, ready = ready,
        name = L["Hearthstone"] }
    end
  end
  if Settings().noRecallSpells then return out end
  for _, e in ipairs(ns.RECALL_SPELLS) do
    if Geo.SpellKnown(e.spell) then
      local charges = e.reagent and Geo.ItemCount(e.reagent) or nil
      local p = not e.bind and Geo.TeleportDest(e) or nil
      if (charges == nil or charges > 0) and (e.bind or p) then
        local name = Geo.SpellName(e.spell)
        out[#out + 1] = { key = e.spell, spell = e.spell, bind = e.bind, p = p, cast = e.cast, cd = e.cd or 0,
          ready = Geo.SpellReady(e.spell), charges = charges, reagent = e.reagent, name = name or ("#" .. e.spell) }
      end
    end
  end
  return out
end

-- State of the ways back, saved with a Roadbook to tell later whether it changed:
-- { [key] = { ready = server time when usable (0 when usable now), charges }, bind = bind location name }.
function Geo.RecallState()
  local now = time and time() or 0
  local state = { bind = GetBindLocation and GetBindLocation() or nil, src = {} }
  for _, s in ipairs(Geo.RecallSources()) do
    local left = math.floor(s.ready + 0.5)
    -- Usable now: 0, not the current time (it would move with the clock and look like a change).
    state.src[tostring(s.key)] = { ready = left > 0 and (now + left) or 0, charges = s.charges }
  end
  return state
end

-- The ways back changed since `saved` (Geo.RecallState): one more or less, a cooldown used or
-- reset (not one ended at its saved end), a rune more or less, another bind location. Returns true and what
-- changed (for the trace).
function Geo.RecallChanged(saved, now)
  if not saved then return true, "no saved state" end
  now = now or Geo.RecallState()
  local clock = time and time() or 0
  if saved.bind ~= now.bind then return true, "bind " .. tostring(saved.bind) .. " -> " .. tostring(now.bind) end
  local a, b = saved.src or {}, now.src or {}
  for k, v in pairs(a) do
    local w = b[k]
    if not w then return true, k .. " no longer available" end
    if w.charges ~= v.charges then
      return true, k .. " charges " .. tostring(v.charges) .. " -> " .. tostring(w.charges)
    end
    local sv, nv = v.ready or 0, w.ready or 0
    -- A cooldown ended at its saved end is not a change (the plan counted on it).
    local ended = sv ~= 0 and nv == 0 and clock >= sv - K.RECALL_TOLERANCE
    -- Usable now (0) against on cooldown: a change; both on cooldown: the end time moved.
    if not ended and ((sv == 0) ~= (nv == 0) or (sv ~= 0 and math.abs(nv - sv) > K.RECALL_TOLERANCE)) then
      return true, k .. " ready " .. sv .. " -> " .. nv
    end
  end
  for k in pairs(b) do if not a[k] then return true, k .. " now available" end end
  return false
end

-- Teleport step (kind "hearth") with the way back `src` to `destP`.
function Geo.RecallStep(src, destP, gain)
  local dest = AreaName(destP.area) or destP.zoneName or destP.name or "?"
  local title
  if src.key == "hearth" then
    title = L["Hearthstone: back to "] .. dest
  elseif src.bind then
    title = src.name .. L[": back to "] .. dest
  else
    title = src.name
  end
  return { kind = "hearth", work = 0, gain = gain, via = src.key, bindDest = src.bind or nil,
    p = { c = destP.c, x = destP.x, y = destP.y, area = destP.area, ui = destP.ui, mx = destP.mx, my = destP.my,
      zoneName = destP.zoneName, teleport = true, cast = src.cast },
    task = { title = title, xp = 0, hearth = true, spell = src.spell } }
end

-- seconds of computation for a Roadbook, at most (solver budget, shown in the waiting messages)
K.PLAN_TIME = 30

-- Runs the solver on the facts (Geo.Facts), inside the computation coroutine: the Result of
-- RouteSolver.Plan.Run (contracts/route-solver.md).
function Geo.Solve(facts)
  local ctx = RouteSolver.Context.New({ clock = function() return debugprofilestop() / 1000 end, pause = Geo.Yield,
    seed = 12345, maxTime = K.PLAN_TIME, maxEvals = 40000 })
  return RouteSolver.Plan.Run(facts, ctx)
end

-- The game step of a quest step s of the facts (a member of a dungeon visit too) done at the point p;
-- tasks: the tasks of the list by quest id (Geo.CustomTask). The service shortcut: its step.
function Geo.QuestStep(s, tasks, p)
  if s.kind == "service" then
    local sv = Geo.ServiceStep() or { kind = "service", work = 0, task = { title = s.title, service = s.service,
      xp = 0 } }
    sv.p = p
    return sv
  end
  local task = tasks[s.quest]
  local st = { kind = s.kind, task = task, p = p, key = s.key, escort = s.escort, glue = s.glue }
  if s.place then st.search = { i = s.place, n = s.places } end
  if s.kind == "obj" then
    for _, r in ipairs(task.remaining or {}) do
      if Geo.TargetIndex(task.targets, r.tg) == s.target then st.r = r end
    end
    st.afterSource = s.objective and s.objective.needsSource or nil
    if s.cands and s.cands[1] and s.cands[1].spot then -- hunting spots (Spots.Candidates): the one chosen
      st.spots = #s.cands
      for _, c in ipairs(s.cands) do
        if c.p == p then st.spot = c.spot end
      end
    end
  elseif s.kind == "skill" then
    st.skill = { skill = s.skill, need = s.need, have = s.have, name = s.name }
    st.atPickUp = s.atPickUp or nil
    for _, e in ipairs(Geo.SkillTrainers(s.skill)) do
      if p and Dist(e.p, p) == 0 then st.npc = e.name end
    end
    st.nopin = not st.npc or nil
  elseif s.kind == "turnin" then
    st.xp = task.xp
  end
  return st
end

-- The game step of a step of the solver's Result (entry: step, point, endAt, onSpot, xp; facts: Geo.Facts);
-- built from the Result only (spec 004 FR-003): a quest step (Geo.QuestStep), a dungeon visit with its
-- members, a teleport, a bind, a flight path activated.
function Geo.GameStep(entry, tasks, facts)
  local s, p = entry.step, entry.point or entry.step.p
  local st
  if s.kind == "dungeon" then
    local members = {}
    for i, m in ipairs(s.members) do members[i] = Geo.QuestStep(m, tasks, m.points[1]) end
    st = { kind = "dungeon", p = p, key = "dungeon:" .. tostring(s.instance) .. "#" .. tostring(s.wave),
      task = { dungeon = s.instance, members = members, xp = entry.xp, title = Geo.VisitTitle(members, s.instance) } }
    for _, m in ipairs(members) do m.inside = st end
  elseif s.kind == "hearth" then
    for _, src in ipairs(facts.world.recall or {}) do
      if tostring(src.key) == tostring(s.via) then st = Geo.RecallStep(src, s.p, s.gain) end
    end
  elseif s.kind == "bind" then
    st = { kind = "bind", p = p, bindP = p, task = { title = L["Bind your hearthstone: "] .. (AreaName(p.area) or "?"),
      npc = s.inn and s.inn.name, xp = 0, bind = true } }
  elseif s.kind == "fm" then
    st = Geo.FlightMasterStep(s.fm)
    st.laterFM = s.near or nil -- activated for later trips, not for a gain of this route
  else
    st = Geo.QuestStep(s, tasks, p)
  end
  if not st then return nil end
  st.at, st.work = entry.endAt, entry.onSpot or 0
  if s.kind == "obj" or s.kind == "turnin" or s.kind == "dungeon" then st.xp = entry.xp end
  return st
end

-- Game route of the solver's Result `out` for the facts: the game steps (Geo.GameStep), a boarding step before
-- a step for each transport its leg takes (none before a teleport or an escort), each task's steps in
-- task.stops. Returns the route and its info.
function Geo.FromSolver(facts, out, tasks)
  local pl = facts.player
  local route, levels = { { kind = "start", p = pl.pos, work = 0, at = 0 } }, { pl.level }
  for _, e in ipairs(out.route) do
    local st = Geo.GameStep(e, tasks, facts)
    if st then
      if e.step.kind ~= "hearth" and not e.step.glue then
        for _, b in ipairs(e.legs or {}) do
          route[#route + 1] = Geo.TravelStep(b, route[#route].at or 0) -- on the way
          levels[#route] = levels[#route - 1]
        end
      end
      route[#route + 1] = st
      levels[#route] = e.level
    end
  end
  local ids, count = {}, 0
  for _, task in pairs(tasks) do task.stops = {} end
  for i = 2, #route do
    local st = route[i]
    if st.kind == "dungeon" then st.task.stops = { st } end
    for _, m in ipairs(st.kind == "dungeon" and st.task.members or { st }) do
      local id = m.task and m.task.id
      if id then
        table.insert(m.task.stops, m)
        if not ids[id] then ids[id], count = true, count + 1 end
      end
    end
  end
  local info = { total = out.total, xp = out.xp, mobXP = out.mobXP, levels = levels, speed = pl.speed,
    plevel = pl.level, taxi = TaxiCount(), count = count }
  return route, info
end

-- History of a Roadbook computed again: the steps done of the saved Roadbook `fz` (isDone(st)) come
-- first, in their order, with their time and level as planned, marked done for good; then the new
-- steps `rest` (route from a start step, info `restInfo`), their times following the last step done.
-- Fills info (it can be restInfo itself) with the totals of the whole: xp, mobXP, count, total, levels.
-- Returns the merged route.
function Geo.KeepDone(fz, isDone, rest, restInfo, info)
  local old = fz.route
  local oldLv = fz.info.levels or {}
  local restLv, restTotal = restInfo.levels or {}, restInfo.total or 0
  local route, levels = { old[1] }, { oldLv[1] or restLv[1] }
  local t0, kept, dropped = 0, 0, {}
  for i = 2, #old do
    local st = old[i]
    if not isDone(st) then
      if st.task and st.task.id then dropped[#dropped + 1] = Geo.StepTrace(st) end
    else
      kept = kept + 1
      if not st.done then Geo.Trace("keepdone", "marked done for good: " .. Geo.StepTrace(st)) end
      st.done = true
      route[#route + 1] = st
      levels[#levels + 1] = oldLv[i] or levels[#levels]
      t0 = math.max(t0, st.at or 0)
    end
  end
  if #route == 1 then -- nothing done: the new route as it is
    route, levels, t0 = rest, restLv, 0
  else
    for i = 2, #rest do
      rest[i].at = t0 + (rest[i].at or 0)
      route[#route + 1] = rest[i]
      levels[#levels + 1] = restLv[i] or levels[#levels]
    end
  end
  Geo.Trace("keepdone", string.format("%d step(s) done kept, %d not done dropped (%s), %d new step(s)",
    kept, #dropped, table.concat(dropped, "; "), #rest - 1))
  local xp, mobXP, ids = 0, 0, {}
  for i = 2, #route do
    local st = route[i]
    if st.kind == "turnin" or st.kind == "dungeon" then xp = xp + (st.xp or 0) end
    if st.kind == "obj" then mobXP = mobXP + (st.xp or 0) end
    if st.task and st.task.id then ids[st.task.id] = true end
  end
  local count = 0
  for _ in pairs(ids) do count = count + 1 end
  info.xp, info.mobXP, info.count = xp + mobXP, mobXP, count
  info.total, info.levels = t0 + restTotal, levels
  return route
end

-- Roadbook computation in the background (spread over several frames).
-- cb(route, err, info) when done; a newer request replaces the running one, and its result goes to
-- the callbacks of both. opts: a Roadbook adapted (Geo.PlanCustom).
function Geo.RequestPlan(cb, opts)
  if cb then
    State.planCbs = State.planCbs or {}
    local dup = false
    for _, f in ipairs(State.planCbs) do if f == cb then dup = true break end end
    if not dup then table.insert(State.planCbs, cb) end
  end
  local co = coroutine.create(function() return Geo.PlanCustom(opts) end)
  local function finish(route, err, info)
    State.lastPlanError = not route and err or nil
    local cbs = State.planCbs or {}
    State.planCbs = nil
    for _, f in ipairs(cbs) do
      local ok, e = pcall(f, route, err, info)
      if not ok then Print(L["Error after computing the Roadbook: "] .. tostring(e)) end
    end
  end
  Geo.RunSliced(co, finish, function(message)
    Print(L["|cffff6060Roadbook computation error|r: "] .. tostring(message))
    finish(nil, L["Computation error: "] .. tostring(message))
  end)
end

-- Shared with the next files.
