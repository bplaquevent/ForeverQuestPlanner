-- Roadbook tab with every quest of the list left out by the solver: no Roadbook, yet each quest shows why.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns = H.session()
env.UnitLevel = function() return 25 end
local Geo, State = ns.Geo, ns.State
ns.QDB.lib = { Enum = { factionRaceMasks = {} } }
Geo.CustomList = function() return { { id = 7, title = "Seven", level = 28 } } end
Geo.Frozen = function() return nil end

State.customUnplanned = { { id = 7, title = "Seven", reason = "level 28 required" } }
local q = Geo.RoadbookQuests(nil)
check("no Roadbook: the quest is flagged not planned", q[1] and q[1].unplanned == true)
check("no Roadbook: it keeps its reason", q[1] and q[1].reason == "level 28 required")

State.customUnplanned = nil
q = Geo.RoadbookQuests(nil)
check("no Roadbook, no computation yet: not flagged", q[1] and not q[1].unplanned)
finish()
