-- Adaptive following (specs/005-adaptive-following): the old rule is replaced, the rest stays, US3.
local A = dofile("tests/adaptive/support.lua")
local Coverage = dofile("tests/coverage.lua")

describe("FR-007 the old rule is gone", function()
  it("has no check, rule, constant or string of the steps on the spot first", function()
    local t = A.session(0)
    for _, name in ipairs({ "NearbyCheck", "RouteRules", "StepLevelOk", "nearSeen" }) do
      assert.is_nil(t.CP[name], name)
    end
    for _, name in ipairs({ "ApplyNearFirst", "StepsReachable", "MaxQuestLevel" }) do
      assert.is_nil(t.Geo[name], name)
    end
    assert.is_nil(t.ns.K.NEARBY_RADIUS)
    assert.is_nil(t.ns.K.NEARBY_KINDS)
    local frFR = Coverage.Read("Locales/frFR.lua")
    assert.is_nil(frFR:find("Step nearby first", 1, true))
    assert.is_nil(frFR:find("Steps in this city first", 1, true))
  end)
  it("keeps what the quest descriptions use", function()
    local t = A.session(0)
    assert.is_function(t.Geo.IsEliteQuest)
  end)
  it("adds no setting: the threshold is fixed", function()
    local t = A.session(0)
    for _, p in ipairs(t.ns.K.PARAMS or {}) do assert.is_nil((p.key or ""):find("ADAPT", 1, true)) end
  end)
end)

describe("FR-008 unchanged recomputations", function()
  it("keeps the replanning on landing, ways back and steps done ahead", function()
    local t = A.session(0)
    for _, name in ipairs({ "CheckLanding", "Reroute", "RecallCheck", "AheadCheck" }) do
      assert.is_function(t.CP[name], name)
    end
  end)
end)

describe("FR-010 no saved data change", function()
  it("keeps the structure version of every set of saved data", function()
    local ns = {}
    assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
    -- settings 3: the step 2 -> 3 of specs/008-session-trace (FR-011), spec 005 itself added none
    assert.are.same({ 3, 1, 6 }, { ns.Migrations.Current("settings"), ns.Migrations.Current("questLogs"),
      ns.Migrations.Current("capture") })
  end)
end)
