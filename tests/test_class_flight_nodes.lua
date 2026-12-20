-- Spec 006 (class flight nodes): a flight node OpenMap restricts to one class is known to a character of that
-- class without being learned at a flight map; the count of learned nodes stays the learned ones.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local learned = {}
local env, ns, log = H.session(nil, {
  ["OpenMapLink.lua"] = function(ns)
    ns.OM.FlightNodes = function()
      return {
        [22] = { name = "Thunder Bluff, Mulgore", c = 1, x = -1197, y = 30, faction = 2 },
        [62] = { name = "Nighthaven, Moonglade", c = 1, x = 7793, y = -2403, faction = 1, class = "DRUID" },
        [63] = { name = "Nighthaven, Moonglade", c = 1, x = 7787, y = -2404, faction = 2, class = "DRUID" },
        [69] = { name = "Moonglade", c = 1, x = 7470, y = -2123, faction = 2 },
      }
    end
    ns.OM.FlightPaths = function() return { { from = 63, to = 22, length = 15876 } } end
    ns.OM.LearnedFlights = function() return learned end
  end,
})
log.fire("ADDON_LOADED", "ForeverQuestPlanner")
local Geo, CP, RouteSolver = ns.Geo, ns.CP, ns.RouteSolver
env.UnitFactionGroup = function() return "Horde" end
env.UnitClass = function() return "Druide", "DRUID" end
env.C_TaxiMap = { GetTaxiNodesForMap = function()
  return { { nodeID = 22, name = "Thunder Bluff, Mulgore" }, { nodeID = 63, name = "Havrenuit, Reflet-de-Lune" },
    { nodeID = 69, name = "Reflet-de-Lune" } }
end }
Geo.Docks = function() return { docks = {}, links = {} } end
Geo.Passes = function() return {} end

local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- the druid: the class node is known, nothing is learned
local known, learnedCount = Geo.KnownNodes()
check("druid: the class node is known", known[63] == true)
check("druid: the regular flight master is not known", known[69] == nil)
check("druid: the node of the other faction is not known", known[62] == nil)
check("druid: the count is the learned nodes only", learnedCount == 0 and count(known) == 1)

-- the world as the solver's facts read it
Geo.liveWorld = nil
local W = Geo.World()
check("world: the class node is known, its one-way path to Thunder Bluff is there",
  W.nodes[63] and W.nodes[63].known == true and W.edges[63] and W.edges[63][1][1] == 22 and W.edges[22] == nil)
check("world: the class node's flight is offered by a dialogue, the regular one's is not",
  W.nodes[63].dialogue == true and W.nodes[69] and W.nodes[69].dialogue == nil)
local nodes = {}
for _, n in pairs(W.nodes) do nodes[#nodes + 1] = n end
local start = RouteSolver.Network.KnownStart({ world = { nodes = nodes } })
check("facts: the class node is known at the start", start[63] == true and start[69] == nil)
local unknown = RouteSolver.Search.UnknownFlightMasters({ core = {}, P = { known = start, world = { fms = {
  { id = 11798, node = 63, name = "Bunthen Plainswind" }, { id = 12740, node = 69, name = "Faustron" } } } } })
check("no activation step for the class node, the regular one stays to activate",
  #unknown == 1 and unknown[1].node == 69)

-- a saved activation step of the class node counts as done (computed before the fix)
check("saved activation step of the class node: done", CP.StepDone({ kind = "fm", fmHub = { node = 63 },
  task = {} }) == true)
check("activation step of a regular node: not done", CP.StepDone({ kind = "fm", fmHub = { node = 69 },
  task = {} }) == false)

-- a learned node is counted, the class node is not
learned = { ["Reflet-de-Lune"] = true }
known, learnedCount = Geo.KnownNodes()
check("learned list: both known, only the learned one counted", known[63] and known[69] and learnedCount == 1)

-- another class: the node is neither known nor usable
env.UnitClass = function() return "Chaman", "SHAMAN" end
learned = {}
known, learnedCount = Geo.KnownNodes()
check("shaman: the class node is not known", known[63] == nil and learnedCount == 0)
check("shaman: the class node is not usable", Geo.NodeUsable(63) == false)
finish()
