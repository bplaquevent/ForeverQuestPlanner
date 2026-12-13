-- Two flight nodes with one name (a goblin town's flight master of each faction, OpenMap's nodes 18 and 19 of
-- Booty Bay): a learned flight point is the node the character can use, whatever the order the game lists them in.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local NAME = "Baie-du-Butin, Strangleronce"
local learned = { [NAME] = true }
local env, ns, log = H.session(nil, {
  ["OpenMapLink.lua"] = function(ns)
    ns.OM.FlightNodes = function()
      return {
        [18] = { name = "Booty Bay, Stranglethorn", c = 0, x = -14444.3, y = 509.6, faction = 2 },
        [19] = { name = "Booty Bay, Stranglethorn", c = 0, x = -14473.0, y = 464.1, faction = 1 },
      }
    end
    ns.OM.LearnedFlights = function() return learned end
  end,
})
log.fire("ADDON_LOADED", "ForeverQuestPlanner")
local Geo, CP = ns.Geo, ns.CP
env.UnitClass = function() return "Chaman", "SHAMAN" end

local function Read(order, faction)
  env.UnitFactionGroup = function() return faction end
  env.C_TaxiMap = { GetTaxiNodesForMap = function()
    local out = {}
    for _, id in ipairs(order) do out[#out + 1] = { nodeID = id, name = NAME } end
    return out
  end }
  Geo.taxiNames, Geo.knownCache = nil, nil
  return Geo.KnownNodes()
end

for _, order in ipairs({ { 18, 19 }, { 19, 18 } }) do
  local tag = " (game order " .. order[1] .. ", " .. order[2] .. ")"
  local known, count = Read(order, "Horde")
  check("Horde: its node of the name is known" .. tag, known[18] == true and known[19] == nil and count == 1)
  check("Horde: the landing checked at its node" .. tag, CP.NearDest(NAME, Geo.NodePoint(18)) == true)
  known, count = Read(order, "Alliance")
  check("Alliance: its node of the name is known" .. tag, known[19] == true and known[18] == nil and count == 1)
end

finish()
