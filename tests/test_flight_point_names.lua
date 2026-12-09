-- Spec 007 (flight point names): a step that activates a flight master is titled by its flight point's name
-- (the game's, else OpenMap's, else its zone and flight master); flight and dock steps keep their names.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns = H.session(nil, {
  ["OpenMapLink.lua"] = function(ns)
    ns.OM.FlightNodes = function()
      return {
        [23] = { name = "Orgrimmar, Durotar", c = 1, x = 1677, y = -4315, faction = 2 },
        [25] = { name = "The Crossroads, The Barrens", c = 1, x = -441, y = -2596, faction = 2 },
        [77] = { name = "Camp Taurajo, The Barrens", c = 1, x = -2380, y = -1882, faction = 2 },
      }
    end
    ns.OM.FlightPaths = function() return { { from = 25, to = 77, length = 2200 } } end
    ns.OM.LearnedFlights = function() return {} end
  end,
})
local Geo, CP, L = ns.Geo, ns.CP, ns.L
env.UnitFactionGroup = function() return "Horde" end
local gameNames = {
  { nodeID = 25, name = "La Croisée, Les Tarides" }, { nodeID = 77, name = "Camp Taurajo, Les Tarides" },
  { nodeID = 23, name = "Orgrimmar, Durotar" },
}
local list = gameNames
env.C_TaxiMap = { GetTaxiNodesForMap = function() return list end }
local areas = { [17] = "Les Tarides", [14] = "Durotar" }
env.C_Map = { GetAreaInfo = function(id) return areas[id] end }
Geo.Docks = function() return { docks = {}, links = {} } end
Geo.Passes = function() return {} end
Geo.taxiNames = nil

local prefix = L["Activate the flight path of "]
local devrak = { id = 3615, node = 25, name = "Devrak", p = { c = 1, x = -437, y = -2596, area = 17 } }
local omusa = { id = 10378, node = 77, name = "Omusa Thunderhorn", p = { c = 1, x = -2384, y = -1880, area = 17 } }

-- User Story 1, scenario 1: two flight masters of one zone, two titles naming their flight points
local a, b = Geo.FlightMasterStep(devrak), Geo.FlightMasterStep(omusa)
check("La Croisée titled by its flight point", a.task.title == prefix .. "La Croisée, Les Tarides")
check("Camp Taurajo titled by its flight point", b.task.title == prefix .. "Camp Taurajo, Les Tarides")
check("the two titles differ", a.task.title ~= b.task.title)
check("fmHub names the flight point",
  a.fmHub.name == "La Croisée, Les Tarides" and b.fmHub.name == "Camp Taurajo, Les Tarides")

-- scenario 2: a flight master alone in its zone
local org = Geo.FlightMasterStep({ id = 3310, node = 23, name = "Doras",
  p = { c = 1, x = 1676, y = -4313, area = 14 } })
check("a flight master alone in its zone: titled by its flight point", org.task.title == prefix .. "Orgrimmar, Durotar")

-- scenario 3: the Objective button and its chat line show the title
local title = CP.StepSummary(a)
check("Objective button: the title", title:find(prefix .. "La Croisée, Les Tarides", 1, true) ~= nil)
check("chat line: the title", CP.StepLine(a):find(prefix .. "La Croisée, Les Tarides", 1, true) ~= nil)

-- FR-002 level 2: the game gives no name for the node: OpenMap's name of the same flight point
list = { gameNames[2], gameNames[3] }
Geo.taxiNames = nil
check("no game name: OpenMap's name of the flight point",
  Geo.FlightMasterStep(devrak).task.title == prefix .. "The Crossroads, The Barrens")
list = gameNames
Geo.taxiNames = nil

-- FR-002 level 3: no name at all: the zone and the flight master
local lost = Geo.FlightMasterStep({ id = 1, node = 999, name = "Devrak", p = { c = 1, x = 0, y = 0, area = 17 } })
check("no name at all: zone and flight master", lost.task.title == prefix .. "Les Tarides (Devrak)"
  and lost.fmHub.name == "Les Tarides (Devrak)")

-- User Story 2, scenario 1: a flight step names its flight points as the activation step does
Geo.liveWorld = nil
local W = Geo.World()
check("world: the game's names of the nodes",
  W.nodes[25].name == "La Croisée, Les Tarides" and W.nodes[77].name == "Camp Taurajo, Les Tarides")
local fly = Geo.TravelStep({ mode = "flight", from = { c = 1, x = -441, y = -2596 },
  to = { c = 1, x = -2380, y = -1882 }, fromName = W.nodes[25].name, toName = W.nodes[77].name }, 0)
check("flight step: named by the flight points", fly.task.title ==
  L["Take the flight"] .. L[": "] .. "La Croisée, Les Tarides -> Camp Taurajo, Les Tarides")
check("one flight point, one name for both kinds of steps", a.fmHub.name == W.nodes[25].name)

-- scenarios 2 and 3: docks named by the town of the nearest flight point, else the zone, else the line
local mapped = true
env.CreateVector2D = function(x, y) return { x = x, y = y } end
env.C_Map.GetMapPosFromWorldPos = function() if mapped then return 1411 end end
env.C_Map.GetMapInfo = function() return { name = "Durotar" } end
check("dock near Orgrimmar: the town", Geo.DockName(1, 1300, -4400, "Zeppelin") == "Orgrimmar")
check("dock far from every flight point: the zone", Geo.DockName(1, 9000, 9000, "Zeppelin") == "Durotar")
mapped = false
check("dock with no map: the line's name", Geo.DockName(1, 9000, 9000, "Zeppelin") == "Zeppelin")
finish()
