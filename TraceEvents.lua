-- Forever Quest Planner: the session trace's sources (specs/008-session-trace): the player's position while
-- moving and at the events that move them (User Story 1), and the game events of K.TRACE_EVENTS, used by the
-- addon or not, reduced to their numbers (User Story 2). Entries go to the store (Trace.lua).
-- Loaded just before Events.lua, which starts it at login and by /fqp trace on.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local Dist, GetObjectives, Guard, K = ns.Dist, ns.GetObjectives, ns.Guard, ns.K
local LogQuests, PlayerPos, Trace = ns.LogQuests, ns.PlayerPos, ns.Trace

local TraceEvents = {}

K.TRACE_POS_TICK = 1 -- s between two looks at the position
K.TRACE_POS_EVERY = 5 -- s at least between two positions while moving
K.TRACE_POS_YARDS = 20 -- yards moved at least for a new position
K.TRACE_OBJ_EVERY = 1 -- s at least between two readings of the objectives

-- The game events recorded, by their game names (FR-014); one absent from the client is not listened to.
K.TRACE_EVENTS = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
  "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_LOG_UPDATE", "TAXIMAP_OPENED",
  "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD",
  "UNIT_SPELLCAST_SUCCEEDED", "MERCHANT_SHOW", "TRAINER_SHOW", "MAIL_SHOW", "BANKFRAME_OPENED",
  "PLAYER_UPDATE_RESTING", "GROUP_ROSTER_UPDATE", "HEARTHSTONE_BOUND", "UI_ERROR_MESSAGE" }
-- The events that record the position at once (the position entry is the event's entry).
local POSITION_EVENTS = { ZONE_CHANGED = true, ZONE_CHANGED_NEW_AREA = true, PLAYER_CONTROL_LOST = true,
  PLAYER_CONTROL_GAINED = true, PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true,
  PLAYER_ENTERING_WORLD = true, UNIT_SPELLCAST_SUCCEEDED = true }
-- The events of a dialogue with an NPC: the creature's id is recorded.
local NPC_EVENTS = { GOSSIP_SHOW = true, QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true,
  MERCHANT_SHOW = true, TRAINER_SHOW = true }
-- The events that tell the instance type (the game gives no position inside an instance).
local INSTANCE_EVENTS = { PLAYER_ENTERING_WORLD = true, ZONE_CHANGED_NEW_AREA = true }
-- Out of combat only (too many in a fight, and nothing to learn there).
local CALM_EVENTS = { UNIT_SPELLCAST_SUCCEEDED = true, UI_ERROR_MESSAGE = true }
local POS_ORDER = { "m", "c", "x", "y", "zone", "sub", "why" }
local EV_ORDER = { "e" }

local frame = CreateFrame("Frame")
local state = { ticker = nil, last = nil, xp = nil, max = nil, level = nil, objectives = nil, objAt = nil,
  listened = {} }

local function Now() return GetTime() end

-- The creature's id of a unit (from its GUID), never a player's.
local function CreatureId(unit)
  local guid = UnitGUID(unit)
  return type(guid) == "string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
end

-- The instance type ("none" outside, "party", "raid"…): a game constant, never a text.
local function InstanceType()
  if not IsInInstance then return nil end
  local _, kind = IsInInstance()
  return kind
end

-- The number and boolean arguments of an event, as a1…an (their place kept); its texts never (FR-006).
local function Numbers(fields, ...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "number" or type(v) == "boolean" then fields["a" .. i] = v end
  end
  return fields
end

-- The position now, with what made it be recorded; false when it cannot be read.
function TraceEvents.Position(why, extra)
  local p = PlayerPos()
  if not p then return false end
  local f = extra or {}
  f.m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  f.c, f.x, f.y, f.why = p.c, p.x, p.y, why
  f.zone, f.sub = GetZoneText and GetZoneText(), GetSubZoneText and GetSubZoneText()
  Trace.Add("pos", f, POS_ORDER)
  state.last = { c = p.c, x = p.x, y = p.y, t = Now() }
  return true
end

-- The objectives of the quests of the log against the last ones seen: one entry per change.
function TraceEvents.Objectives(baseline)
  local now = Now()
  if not baseline and state.objAt and now - state.objAt < K.TRACE_OBJ_EVERY then return end
  state.objAt = now
  local seen = {}
  for _, q in ipairs(LogQuests()) do
    local before = state.objectives and state.objectives[q.id]
    local objs = GetObjectives(q.id)
    seen[q.id] = {}
    for i, o in ipairs(objs) do
      seen[q.id][i] = o.have
      if not baseline and before and before[i] ~= o.have then
        Trace.Add("obj", { q = q.id, i = i, have = o.have, need = o.need }, { "q", "i", "have", "need" })
      end
    end
  end
  state.objectives = seen
end

-- Every K.TRACE_POS_TICK s: a position when the player moved far enough since long enough (FR-001).
function TraceEvents.Tick()
  if not Trace.On() then return end
  if state.objectives then TraceEvents.Objectives() end
  local p = PlayerPos()
  if not p then return end
  local last = state.last
  if last then
    if Now() - last.t < K.TRACE_POS_EVERY then return end
    local d = Dist(last, p)
    if d and d < K.TRACE_POS_YARDS then return end
  end
  TraceEvents.Position("move")
end

local function ReadXP()
  state.xp, state.max, state.level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
end

-- The experience gained since the last update, and the creature killed when the target is one, dead.
local function XPEntry()
  local xp, max, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
  local d
  if type(state.xp) == "number" and type(xp) == "number" then
    d = (level ~= state.level and type(state.max) == "number") and (state.max - state.xp + xp) or (xp - state.xp)
  end
  local npc = UnitIsDead and UnitIsDead("target") and CreatureId("target") or nil
  Trace.Add("xp", { d = d, xp = xp, max = max, lvl = level, npc = npc }, { "d", "xp", "max", "lvl", "npc" })
  ReadXP()
end

-- One game event of the list (FR-003).
function TraceEvents.OnEvent(event, ...)
  if not (Trace.On() and state.listened[event]) then return end
  if CALM_EVENTS[event] and UnitAffectingCombat and UnitAffectingCombat("player") then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" and (...) ~= "player" then return end
  if event == "QUEST_LOG_UPDATE" then return TraceEvents.Objectives() end
  if event == "PLAYER_XP_UPDATE" then return XPEntry() end
  local inst = INSTANCE_EVENTS[event] and InstanceType() or nil
  if POSITION_EVENTS[event] and TraceEvents.Position(event, Numbers({ inst = inst }, ...)) then return end
  local f = Numbers({ e = event, inst = inst }, ...)
  if NPC_EVENTS[event] then
    f.npc = CreatureId("npc")
    return Trace.Add("npc", f, EV_ORDER)
  end
  if event == "GROUP_ROSTER_UPDATE" then f.n = GetNumGroupMembers and GetNumGroupMembers() end
  if event == "PLAYER_UPDATE_RESTING" then f.rest = IsResting and IsResting() and true or false end
  Trace.Add("ev", f, EV_ORDER)
end

frame:SetScript("OnEvent", function(_, event, ...) Guard(TraceEvents.OnEvent, event, ...) end)

-- Recording starts: events listened to, positions looked at, the start position and figures read.
function TraceEvents.Start()
  if state.started then return end
  state.started = true
  for _, event in ipairs(K.TRACE_EVENTS) do
    state.listened[event] = true
    if event == "UNIT_SPELLCAST_SUCCEEDED" and frame.RegisterUnitEvent then
      pcall(frame.RegisterUnitEvent, frame, event, "player")
    else
      pcall(frame.RegisterEvent, frame, event)
    end
  end
  state.ticker = C_Timer.NewTicker(K.TRACE_POS_TICK, function() Guard(TraceEvents.Tick) end)
  state.last = nil
  ReadXP()
  TraceEvents.Objectives(true)
  -- the rest state: PLAYER_UPDATE_RESTING only tells a change, never the state at the start
  TraceEvents.Position("start", { rest = IsResting and IsResting() and true or false, inst = InstanceType() })
end

-- Recording stops (/fqp trace off).
function TraceEvents.Stop()
  state.started = false
  if state.ticker and state.ticker.Cancel then state.ticker:Cancel() end
  state.ticker, state.last, state.objectives, state.listened = nil, nil, nil, {}
  frame:UnregisterAllEvents()
end

-- Shared with the next files.
ns.TraceEvents = TraceEvents
