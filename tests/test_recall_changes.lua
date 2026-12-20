-- Changes of the ways back (hearthstone, class teleports): a cooldown ended at its saved end is not a change; a
-- planned teleport is read once arrived, never during the loading screen.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns = H.session()
local Geo, CP = ns.Geo, ns.CP

local clock = 1000
env.time = function() return clock end

-- Geo.RecallChanged: a cooldown that ended when saved, against a reset, a use or a moved end.
local function state(ready) return { bind = "Orgrimmar", src = { ["556"] = { ready = ready } } } end
check("cooldown ended at its saved end: no change", not Geo.RecallChanged(state(1000), state(0)))
clock = 930
check("cooldown reset before its saved end: a change", Geo.RecallChanged(state(1000), state(0)))
check("way back used: a change", Geo.RecallChanged(state(0), state(1500)))
check("end of the cooldown moved: a change", Geo.RecallChanged(state(1000), state(1200)))

-- CP.RecallCheck around a teleport: the saved state, the state read now, the replans asked.
local rec, now, replans, scheduled = nil, nil, 0, 0
local recall = { kind = "hearth", via = 556 }
Geo.Frozen = function() return { route = { {}, recall, { kind = "fm" } } } end
Geo.FrozenRec = function() return rec end
Geo.RecallState = function() return now end
CP.StepDone = function() return false end
CP.Replan = function() replans = replans + 1 return true end
CP.ScheduleRecallCheck = function() scheduled = scheduled + 1 end
local function reset(focus)
  rec, replans, scheduled, CP.recallTried, CP.recallPlanned = { recall = state(0) }, 0, 0, nil, nil
  CP.CurrentFocus = function() return focus end
end
local loading = { bind = "Orgrimmar", src = {} } -- the game during the loading screen: the hearthstone gone
local arrived = state(1900)

-- Planned: nothing judged before the arrival, then the state read once arrived is saved.
reset(recall)
CP.RecallCast(556)
now = loading
CP.RecallCheck()
check("planned teleport, loading screen: no replan, saved state kept", replans == 0 and rec.recall.src["556"])
CP.RecallArrived()
check("planned teleport arrived: one check scheduled", scheduled == 1)
now = arrived
CP.RecallCheck()
check("planned teleport arrived: no replan, state read saved", replans == 0 and rec.recall == arrived)
CP.RecallCheck()
check("same state again: no replan", replans == 0)

-- Unplanned: the arrival changes nothing, the check adapts the route.
reset({ kind = "obj" })
CP.RecallCast(556)
CP.RecallArrived()
now = arrived
CP.RecallCheck()
check("unplanned teleport: one replan", replans == 1 and scheduled == 1)
finish()
