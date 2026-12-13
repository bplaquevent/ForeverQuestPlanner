-- The session trace's sources (specs/008-session-trace): positions (User Story 1) and game events (User Story 2).
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

local game = { t = 1000, pos = { c = 1, x = 0, y = 0 }, xp = 100, combat = false, target = nil, dead = false,
  npc = nil, members = 3, objectives = { [7] = { { numFulfilled = 2, numRequired = 5 } } } }
local after = {
  ["Geo.lua"] = function(ns) ns.PlayerPos = function() return game.pos and { c = game.pos.c, x = game.pos.x,
    y = game.pos.y } end end,
  ["QuestLog.lua"] = function(ns) ns.LogQuests = function() return { { id = 7 } } end end,
}
local env, ns, log = H.session(nil, after)
local frame = log.frames[#log.frames - 1] -- TraceEvents.lua's, made just before Events.lua's (at load)
env.GetTime = function() return game.t end
env.date = function() return "2026-12-09 10:00:00" end
env.UnitLevel = function() return 12 end
env.UnitXP = function() return game.xp end
env.UnitXPMax = function() return 1000 end
env.UnitAffectingCombat = function() return game.combat end
env.UnitIsDead = function() return game.dead end
env.UnitGUID = function(unit)
  if unit == "target" then return game.target end
  if unit == "npc" then return game.npc end
  return log.who.guid
end
env.GetNumGroupMembers = function() return game.members end
env.IsResting = function() return false end
env.IsInInstance = function() return game.inst ~= nil, game.inst or "none" end
env.GetZoneText = function() return "Durotar" end
env.GetSubZoneText = function() return "Razor Hill" end
env.C_Map.GetBestMapForUnit = function() return 1411 end
env.C_QuestLog.GetQuestObjectives = function(id) return game.objectives[id] end
log.fire("ADDON_LOADED", "ForeverQuestPlanner")
log.fire("PLAYER_LOGIN")
local function Fire(event, ...) frame.fn(frame.frame, event, ...) end
local TE = ns.TraceEvents

local function Fields(line)
  local t, kind, rest = line:match("^([^\t]*)\t([^\t]*)(.*)$")
  local f = {}
  for k, v in (rest or ""):gmatch("\t([^=\t]+)=([^\t]*)") do f[k] = v end
  return t, kind, f
end
local function Current() return (ns.Settings().trace or {}).current or {} end
local function Count() return #Current() end
local function Last() local c = Current() return c[#c] or "" end
local function New(from) -- the entries added since `from`
  local out = {}
  for i = from + 1, Count() do
    local _, kind, f = Fields(Current()[i])
    f.kind = kind
    out[#out + 1] = f
  end
  return out
end

-- Trace off: nothing (User Story 1 scenario 4).
TE.Tick()
Fire("PLAYER_LEVEL_UP", 13)
check("trace off: nothing recorded", Count() == 0)
env.SlashCmdList.FOREVERQUESTPLANNER("trace on")

---------------------------------------------------------------------------
-- Positions (User Story 1, FR-001, FR-002)
---------------------------------------------------------------------------
do
  local n = Count()
  local got = New(0)
  local start = got[#got]
  check("trace on: the position at once", start.kind == "pos" and start.why == "start" and start.m == "1411"
    and start.c == "1" and start.zone == "Durotar" and start.sub == "Razor Hill")
  check("start position: not resting", start.rest == "false")
  check("start position: the instance type (none outside)", start.inst == "none")
  for _ = 1, 3 do
    game.t = game.t + 5
    game.pos.x = game.pos.x + 30
    TE.Tick()
  end
  local moved = New(n)
  check("walking: one position every 5 s", #moved == 3 and moved[3].kind == "pos" and moved[3].why == "move"
    and moved[3].x == "90" and moved[3].y == "0")
  n = Count()
  game.t = game.t + 2
  game.pos.x = game.pos.x + 30
  TE.Tick()
  check("moved 30 yd after 2 s: nothing yet", Count() == n)
  game.t = game.t + 3
  TE.Tick()
  n = Count()
  for _ = 1, 12 do
    game.t = game.t + 5
    TE.Tick()
  end
  check("standing still for 60 s: nothing", Count() == n)
  game.t = game.t + 5
  game.pos.x = game.pos.x + 10
  TE.Tick()
  check("moved under 20 yd: nothing", Count() == n)
  for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }) do
    n = Count()
    Fire(e)
    local got1 = New(n)
    check("position at once: " .. e, #got1 == 1 and got1[1].kind == "pos" and got1[1].why == e)
  end
  n = Count()
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-1-1-8690-0", 8690)
  local cast = New(n)
  check("spell cast out of combat (hearthstone): its position with the spell", #cast == 1
    and cast[1].kind == "pos" and cast[1].why == "UNIT_SPELLCAST_SUCCEEDED" and cast[1].a3 == "8690")
  n = Count()
  game.pos = nil
  Fire("PLAYER_ENTERING_WORLD")
  local nopos = New(n)
  check("position unreadable: no position, the event is", #nopos == 1 and nopos[1].kind == "ev"
    and nopos[1].e == "PLAYER_ENTERING_WORLD")
  n = Count()
  game.t = game.t + 10
  TE.Tick()
  check("position unreadable: no position at a tick", Count() == n)
  game.pos = { c = 1, x = 0, y = 0 }
  -- the instance type at entering the world and at a change of zone area (the game gives no position inside)
  game.inst = "party"
  n = Count()
  Fire("PLAYER_ENTERING_WORLD")
  local inPos = New(n)
  check("entering an instance, position read: inst=party on the position", #inPos == 1 and inPos[1].kind == "pos"
    and inPos[1].inst == "party")
  game.pos = nil
  n = Count()
  Fire("PLAYER_ENTERING_WORLD")
  local inEv = New(n)
  check("in an instance, position unreadable: inst=party on the event", #inEv == 1 and inEv[1].kind == "ev"
    and inEv[1].inst == "party")
  n = Count()
  Fire("ZONE_CHANGED")
  local sub = New(n)
  check("a change of sub zone: no instance type", #sub == 1 and sub[1].inst == nil)
  game.inst, game.pos = nil, { c = 1, x = 0, y = 0 }
  n = Count()
  Fire("ZONE_CHANGED_NEW_AREA")
  local out = New(n)
  check("out of the instance: inst=none", #out == 1 and out[1].inst == "none")
end

---------------------------------------------------------------------------
-- Game events (User Story 2, FR-003, FR-006, FR-014)
---------------------------------------------------------------------------
do
  -- every event of the list gives one entry (the quest log's only when an objective moved, below)
  for _, e in ipairs(ns.K.TRACE_EVENTS) do
    if e ~= "QUEST_LOG_UPDATE" then
      local n = Count()
      Fire(e, e == "UNIT_SPELLCAST_SUCCEEDED" and "player" or nil)
      check("one entry: " .. e, Count() == n + 1)
    end
  end
  local n = Count()
  Fire("CHAT_MSG_SAY", "hello", "Someone")
  check("an event outside the list: nothing", Count() == n)

  n = Count()
  Fire("UI_ERROR_MESSAGE", 51, "Trop loin")
  local err = New(n)
  check("strings of an event never recorded", #err == 1 and err[1].kind == "ev" and err[1].a1 == "51"
    and err[1].a2 == nil and not Last():find("Trop"))
  n = Count()
  Fire("QUEST_TURNED_IN", 1, 450, 0)
  local q = New(n)
  check("quest turned in: its numbers", #q == 1 and q[1].e == "QUEST_TURNED_IN" and q[1].a1 == "1"
    and q[1].a2 == "450" and q[1].a3 == "0")

  -- experience and its source
  game.xp = 100
  Fire("PLAYER_XP_UPDATE", "player")
  game.xp, game.target, game.dead = 250, "Creature-0-1-1-1-1234-0", true
  n = Count()
  Fire("PLAYER_XP_UPDATE", "player")
  local xp = New(n)
  check("experience from a kill: delta and the creature", #xp == 1 and xp[1].kind == "xp" and xp[1].d == "150"
    and xp[1].npc == "1234" and xp[1].xp == "250" and xp[1].lvl == "12")
  game.xp, game.target = 300, "Player-1-ABCDEF"
  n = Count()
  Fire("PLAYER_XP_UPDATE", "player")
  xp = New(n)
  check("experience with a player targeted: no npc", #xp == 1 and xp[1].d == "50" and xp[1].npc == nil)

  -- dialogues
  game.npc = "Creature-0-1-1-1-3143-0"
  n = Count()
  Fire("GOSSIP_SHOW")
  local g = New(n)
  check("dialogue: the creature's id", #g == 1 and g[1].kind == "npc" and g[1].e == "GOSSIP_SHOW"
    and g[1].npc == "3143")

  -- combat filter
  game.combat = true
  n = Count()
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-1-1-133-0", 133)
  Fire("UI_ERROR_MESSAGE", 51, "Trop loin")
  check("in combat: spells and errors left out", Count() == n)
  game.combat = false
  n = Count()
  Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-3-1-1-1-133-0", 133)
  check("another unit's spell: nothing", Count() == n)

  n = Count()
  Fire("GROUP_ROSTER_UPDATE")
  local grp = New(n)
  check("group: the member count", #grp == 1 and grp[1].n == "3")

  -- objective progress
  game.t = game.t + 2
  game.objectives[7] = { { numFulfilled = 3, numRequired = 5 } }
  n = Count()
  Fire("QUEST_LOG_UPDATE")
  local o = New(n)
  check("objective progress: one obj entry", #o == 1 and o[1].kind == "obj" and o[1].q == "7" and o[1].i == "1"
    and o[1].have == "3" and o[1].need == "5")
  game.t = game.t + 2
  n = Count()
  Fire("QUEST_LOG_UPDATE")
  check("no progress: no entry", Count() == n)
end

---------------------------------------------------------------------------
-- Off again: nothing more
---------------------------------------------------------------------------
env.SlashCmdList.FOREVERQUESTPLANNER("trace off")
local n = Count()
game.t = game.t + 10
game.pos.x = game.pos.x + 100
TE.Tick()
Fire("PLAYER_LEVEL_UP", 14)
check("trace off again: nothing", Count() == n)

-- On again while resting: the start position tells it (the event only tells a change).
env.IsResting = function() return true end
env.SlashCmdList.FOREVERQUESTPLANNER("trace on")
local _, kind, f = Fields(Last())
check("start position while resting: rest=true", kind == "pos" and f.why == "start" and f.rest == "true")

finish()
