-- Changes of the ways back (hearthstone, class teleports): a cooldown ended at its saved end is not a change.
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

finish()
