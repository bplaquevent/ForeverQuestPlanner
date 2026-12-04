-- Tracking turned on without a Roadbook: an error of the computation is told with its cause.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local _, ns, log = H.session()
local Geo, CP = ns.Geo, ns.CP
Geo.Tracking = function() return true end
Geo.SetPaused = function() end
Geo.Frozen = function() return nil end
CP.Recompute = function() error("computation broke") end
CP.FocusNext = function() end
CP.RefreshButton = function() end

CP.DoTrackOn()
check("the error and its cause in the chat", table.concat(log.chat, "\n"):find("computation broke", 1, true) ~= nil)
finish()
