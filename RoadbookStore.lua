-- Forever Quest Planner: the saved Roadbook: its steps written and read back, saved after each change,
-- loaded after a /reload, emptied.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local Geo, CP, GeoReady, Settings, State, TaxiCount = ns.Geo, ns.CP, ns.GeoReady, ns.Settings, ns.State, ns.TaxiCount
local Trace = ns.Trace

---------------------------------------------------------------------------
-- Saved Roadbook: once computed, the plan no longer changes until its end, or until a
-- recompute request (change of the list, Recompute icon).
---------------------------------------------------------------------------
-- Quest steps done inside a dungeon (dungeon step of the custom Roadbook).
function Geo.SerializeMembers(members)
  if not members then return nil end
  local out = {}
  for _, m in ipairs(members) do
    local t = m.task or {}
    out[#out + 1] = { kind = m.kind, id = t.id, title = t.title, level = t.level, xp = m.xp,
      objName = m.r and m.r.tg and m.r.tg.name, objKind = m.r and m.r.tg and m.r.tg.kind, count = m.r and m.r.count,
      objSource = m.r and m.r.tg and m.r.tg.sourceItem, key = m.key, afterSource = m.afterSource }
  end
  return out
end

function Geo.DeserializeMembers(list)
  if not list then return nil end
  local out = {}
  for _, m in ipairs(list) do
    out[#out + 1] = { kind = m.kind, xp = m.xp, key = m.key, afterSource = m.afterSource,
      task = { id = m.id, title = m.title, level = m.level },
      r = m.objName and { tg = { name = m.objName, kind = m.objKind, sourceItem = m.objSource }, count = m.count }
        or nil }
  end
  return out
end

-- Fields of a step and of its task saved as they are; the others are written out below.
local STEP_FIELDS = { "kind", "at", "xp", "work", "gain", "spots", "escort", "glue", "via", "bindDest", "search",
  "done", "afterSource", "skill", "npc", "nopin", "laterFM", "key", "atPickUp" }
local TASK_FIELDS = { "id", "title", "level", "xp", "starter", "reqLevel", "tags", "npc", "mode", "from", "dest",
  "kind", "dungeon", "warn", "orderWarn", "spell", "service", "npcId" }

local function CopyFields(from, fields, into)
  for _, k in ipairs(fields) do into[k] = from[k] end
  return into
end

function Geo.SerializeStep(st)
  local t = st.task or {}
  local rec = CopyFields(st, STEP_FIELDS, {})
  rec.fmHub = st.fmHub and { id = st.fmHub.id, node = st.fmHub.node, name = st.fmHub.name,
    p = Geo.CopyPoint(st.fmHub.p) } or nil
  rec.members = Geo.SerializeMembers(t.members)
  rec.spotN = st.spot and st.spot.n
  rec.p = Geo.CopyPoint(st.p)
  local tg = st.r and st.r.tg
  rec.objName, rec.objKind, rec.objSource = tg and tg.name, tg and tg.kind, tg and tg.sourceItem
  rec.count = st.r and st.r.count
  rec.first = t.stops and t.stops[1] == st or nil
  rec.task = CopyFields(t, TASK_FIELDS, {})
  rec.task.destP = Geo.CopyPoint(t.destP)
  return rec
end

-- A saved value as text, the same for the same value.
local function ValueText(v)
  if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. ValueText(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

-- Steps of one task before the save share it again: the same saved task. The steps done of a former
-- plan, whose task of the same quest differs (XP, warnings), keep their own.
function Geo.DeserializeStep(rec, tasks)
  local tr = rec.task or {}
  local key = ValueText(tr) .. "|" .. tostring((rec.kind == "travel" or rec.kind == "dungeon") and rec.at or "")
  local task = tasks[key]
  if not task then
    task = CopyFields(tr, TASK_FIELDS, { stops = {} })
    task.destP = tr.destP
    task.members = Geo.DeserializeMembers(rec.members)
    tasks[key] = task
  end
  local st = CopyFields(rec, STEP_FIELDS, { task = task })
  st.work, st.p, st.fmHub = rec.work or 0, rec.p or {}, rec.fmHub
  st.spot = rec.spotN and { n = rec.spotN } or nil
  st.r = rec.objName and { tg = { name = rec.objName, kind = rec.objKind, sourceItem = rec.objSource },
    count = rec.count } or nil
  if rec.first then task.stops[1] = st end
  return st
end

-- One Roadbook per character, with its progress: the fastest route doing every quest of the list
-- (info.custom). The changes of the list adapt it.
local frozen -- { route, info } (loaded plan), read through Geo.Frozen()

function Geo.FrozenRec()
  return Settings().roadbook
end

local function SerializeRoute(route)
  local steps = {}
  for i = 2, #route do steps[#steps + 1] = Geo.SerializeStep(route[i]) end
  return steps
end

-- The saved steps in the session trace, what its report compares with the actual times (specs/008-session-trace):
-- at each new plan, and again when steps were removed or inserted.
local function TracePlan(steps)
  for i, s in ipairs(steps) do
    -- a step without key (travel, bind, fm…) is named by its title
    local text = not s.key and s.task and s.task.title or nil
    Trace.Add("plan", { i = i, key = s.key, kind = s.kind, at = s.at, work = s.work, text = text },
      { "i", "key", "kind", "at", "work", "text" })
  end
end

-- Saves the steps of the loaded plan again, after they changed (marked, removed, added).
function Geo.SaveRoute()
  local fz, rec = frozen, Geo.FrozenRec()
  if fz and rec then
    rec.steps = SerializeRoute(fz.route)
    if fz.reshaped then TracePlan(rec.steps) end
  end
  if fz then fz.reshaped = nil end
end

-- Steps removed from / inserted into the loaded plan (then saved: Geo.SaveRoute). info.levels, the
-- level after each step, is indexed as the route: both only change together, here.
function Geo.RouteRemove(fz, i)
  table.remove(fz.route, i)
  fz.reshaped = true
  local levels = fz.info.levels
  if levels and i <= #levels then table.remove(levels, i) end
end

-- An inserted step is reached at the level of the step before it.
function Geo.RouteInsert(fz, i, st)
  table.insert(fz.route, i, st)
  fz.reshaped = true
  local levels = fz.info.levels
  if levels and i - 1 <= #levels then table.insert(levels, i, levels[i - 1]) end
end

-- A new or adapted plan, saved (Geo.AdoptPlan, Roadbook.lua: saved, then redrawn).
function Geo.Freeze(route, info)
  local steps = SerializeRoute(route)
  local slim = { count = info.count, xp = info.xp, total = info.total, mobXP = info.mobXP, levels = info.levels,
    speed = info.speed, plevel = info.plevel, skipped = info.skipped, taxi = info.taxi,
    custom = info.custom, unplanned = info.unplanned, dungeons = info.dungeons, discovered = info.discovered }
  Settings().roadbook = { saved = date and date("%H:%M") or "",
    start = Geo.CopyPoint(route[1].p), steps = steps, info = slim, recall = Geo.RecallState() }
  frozen = { route = route, info = info }
  Geo.Trace("freeze", string.format("plan saved: %d step(s), %d done%s", #steps,
    (function() local n = 0 for _, s in ipairs(steps) do if s.done then n = n + 1 end end return n end)(),
    info.custom and ", custom list" or ""))
  TracePlan(steps)
end

-- Saved plan (reloaded after a /reload), or nil.
function Geo.Frozen()
  if frozen then return frozen end
  local rec = Geo.FrozenRec()
  if not (rec and rec.steps and #rec.steps > 0) then return nil end
  -- After a /reload, the QuestieDB map mappings are not loaded yet.
  if not GeoReady() then return nil end
  local route, tasks = { { kind = "start", p = rec.start or {}, work = 0 } }, {}
  for _, r in ipairs(rec.steps) do route[#route + 1] = Geo.DeserializeStep(r, tasks) end
  local info = {}
  for k, v in pairs(rec.info or {}) do info[k] = v end
  info.taxi = TaxiCount()
  frozen = { route = route, info = info }
  return frozen
end

-- Empties the Roadbook (its steps and its progress).
function Geo.ClearFrozen()
  if frozen or Geo.FrozenRec() then Geo.Trace("clear", "plan emptied") end
  frozen = nil
  Settings().roadbook = nil
  State.lastPlanError = nil
end

-- The Roadbook is tracked (a step is focused); not tracked otherwise.
function Geo.Tracking()
  return ns.CP.CurrentFocus() ~= nil
end

-- The tracking is automatic: a Roadbook is followed as soon as it is computed, unless the player
-- paused it. The pause is saved and stays, whatever happens to the Roadbook and its list meanwhile,
-- until the tracking is turned on again or the Roadbook is emptied ("Empty", CP.DoEmpty).
function Geo.Paused()
  return Settings().trackingPaused == true
end

function Geo.SetPaused(paused)
  Settings().trackingPaused = paused and true or nil
end

-- Is the tracking turned on (the "Tracking" box)? The player's setting, not whether a step is
-- followed right now: none is yet during a computation or while the login waits. A finished Roadbook
-- has nothing to follow.
function Geo.TrackingOn()
  return not Geo.Paused() and not Geo.IsFinished()
end

-- Every step of the Roadbook is done: it can only be extended (quests added to the list) or emptied.
function Geo.IsFinished()
  local fz = Geo.Frozen()
  if not fz or #fz.route < 2 then return false end
  for i = 2, #fz.route do
    if not CP.StepDone(fz.route[i]) then return false end
  end
  return true
end

-- The Roadbook exists (saved, or being computed).
function Geo.HasRoadbook()
  if State.computing then return true end
  local rec = Geo.FrozenRec()
  return (rec and rec.steps and #rec.steps > 0) or false
end

-- Marks a step as done (and saves it).
function Geo.MarkDone(st, value)
  if value == nil then value = true end
  Geo.Trace("mark", (value and "done: " or "not done: ") .. Geo.StepTrace(st), st)
  st.done = value or nil
  Geo.SaveRoute()
end
