-- Adaptive following (specs/005-adaptive-following): the check waits while the player cannot follow a change.
local A = dofile("tests/adaptive/support.lua")

describe("FR-001 gates", function()
  local blocked = {
    ["busy (flying, fighting, dead)"] = function(t) t.CP.Busy = function() return true end end,
    ["a service pending"] = function(t) t.Geo.ServicePending = function() return { kind = "vendor" } end end,
    ["a computation under way"] = function(t) t.State.computing = true end,
    ["a computation running over frames"] = function(t) t.State.co = {} end,
    ["a question being asked"] = function(t) t.CP.autoPending = true end,
    ["the tracking paused"] = function(t) t.Geo.Paused = function() return true end end,
    ["no step followed"] = function(t) t.Geo.Tracking = function() return false end end,
    ["no Roadbook"] = function(t) t.Geo.Frozen = function() return nil end end,
    ["no position"] = function(t) t.setPosKnown(false) end,
    ["the map not ready"] = function(t) t.setGeoReady(false) end,
  }
  it("searches when nothing blocks", function()
    local t = A.session(0)
    t.CP.AdaptCheck(true)
    assert.are.equal(1, #t.improves)
  end)
  for what, block in pairs(blocked) do
    it("does not read the game nor search with " .. what, function()
      local t = A.session(0)
      block(t)
      t.CP.AdaptCheck(true)
      assert.are.same({ 0, 0 }, { t.factsCalls, #t.improves })
    end)
  end
end)
