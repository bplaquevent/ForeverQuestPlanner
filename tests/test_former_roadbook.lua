-- An old saved Roadbook holding the former reserved list: loaded, and saved again without it.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns = H.session()
local Geo = ns.Geo
env.UnitLevel = function() return 30 end
env.GetMaxPlayerLevel = function() return 60 end

-- a Roadbook saved by the former version, with its reserved quests
local st = ns.Settings()
st.roadbook = { saved = "10:00", start = { c = 0, x = 0, y = 0 }, steps = { { kind = "fm", p = { c = 0, x = 1, y = 1 },
  task = { title = "a" } } },
  info = { count = 1, xp = 0, total = 0, custom = true, later = { { id = 9, title = "Old", reason = "mount" } } } }
Geo.KnownNodes = function() return {}, 0 end -- known flight paths: read from OpenMap
Geo.ready = true
Geo.areaToUi = Geo.areaToUi or {}
ns.TaxiCount = ns.TaxiCount
local okF, fz = pcall(Geo.Frozen)
check("old Roadbook loaded: " .. tostring(not okF and fz or ""), okF and fz ~= nil and #fz.route == 2)
if okF and fz then
  Geo.RecallState = function() return {} end
  Geo.Trace = function() end
  Geo.Freeze(fz.route, fz.info)
  check("saved again: the reserved list is gone", st.roadbook.info.later == nil and #st.roadbook.steps == 1)
end
finish()
