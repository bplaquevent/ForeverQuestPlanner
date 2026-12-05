-- Roadbook computation, starting a computation (spec 003: FR-001 to FR-004).
-- also tests/test_roadbook_follow.lua: "14a" and "14b" (the computation left pending, in more cases).
local M = dofile("tests/computation/support.lua")
local pt = M.pt

-- A session following the Roadbook whose computation (Geo.RequestPlan) is counted; p.mode "nopos":
-- it fails for want of a position.
local function pending(list)
  local t = M.follow()
  local Geo, CP, State = t.Geo, t.CP, t.State
  local p = { computed = 0, mode = "ok" }
  CP.CurrentFocus = function() return nil end
  CP.ClearFocus = function() end
  CP.FocusNext = function() end
  CP.StopFocus = function() end
  CP.StepDone = function() return false end
  CP.Busy = function() return false end
  CP.RefuseWhileComputing = function() return State.computing == true end
  CP.ShowActive = function() end
  Geo.ServicePending = function() return nil end
  t.env.GetTime = function() return 0 end
  t.ns.Settings().custom = { list = list or { { id = 1 } } }
  Geo.RequestPlan = function(cb)
    p.computed = p.computed + 1
    if p.mode == "nopos" then return cb(nil, "no position", { noPosition = true }) end
    cb({ { kind = "start", p = pt(0) }, M.gameStep("take", 1, 10), M.gameStep("turnin", 1, 20) }, nil,
      { count = 1, xp = 0, total = 0, levels = { 30, 30, 30 }, custom = true })
  end
  return t, p
end

describe("FR-001 needs the position", function()
  it("fails without the character's position", function()
    local _, ns = M.session({ ["Route.lua"] = function(n) n.PlayerPos = function() return nil end end })
    local route, err, info = ns.Geo.PlanCustom()
    assert.is_nil(route)
    assert.are.equal(ns.L["Unknown position (in an instance or map unavailable)."], err)
    assert.is_true(info.noPosition)
  end)
  it("stays pending, and runs once the position is known again", function()
    local t, p = pending()
    t.setPosKnown(false)
    p.mode = "nopos"
    t.CP.Recompute(true)
    assert.is_true(t.State.computePending)
    assert.is_true(t.CP.ComputePending())
    assert.are.equal(1, p.computed)
    p.mode = "ok"
    t.tick()
    assert.are.equal(1, p.computed)
    t.setPosKnown(true)
    t.tick()
    assert.are.equal(2, p.computed)
  end)
end)

describe("FR-002 empty list, turned-in quests, nothing located", function()
  it("leaves out the quests turned in", function()
    local _, ns, log = M.session(M.before("Custom.lua", function(n)
      n.IsCompleted = function(id) return id == 2 end
    end))
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    ns.Settings().custom = { list = { { id = 1 }, { id = 2 } } }
    assert.are.equal(1, #ns.Geo.CustomList())
    assert.are.equal(1, #ns.Geo.CustomRec().list)
  end)
  it("computes nothing for an empty list without a service", function()
    local t, p = pending({})
    t.CP.Recompute(false)
    assert.are.equal(0, p.computed)
    assert.is_nil(t.State.computing)
  end)
  it("fails when no quest of the list can be located, telling each one's reason", function()
    local _, ns = M.session(M.before("Problem.lua", function(n)
      n.LogById = function() return {} end
    end))
    local Geo, L = ns.Geo, ns.L
    Geo.CustomList = function() return { { id = 1, title = "Q" } } end
    Geo.ServiceStep = function() return nil end
    Geo.AwaitTags = function() end
    Geo.CustomTask = function() return nil, L["turn-in NPC not located"] end
    local cp, err, unplanned = Geo.CustomPlanSteps(pt(0), 30)
    assert.is_nil(cp)
    assert.are.equal(L["No quest of the list can be located."], err)
    assert.are.equal("Q", unplanned[1].title)
    assert.are.equal(L["turn-in NPC not located"], unplanned[1].reason)
  end)
end)

describe("FR-003 log captured just before", function()
  it("captures the quest log, then computes", function()
    local order = {}
    local _, ns = M.session(M.before("Roadbook.lua", function(n)
      n.Snapshot = function() order[#order + 1] = "snapshot" end
    end))
    ns.Geo.RequestPlan = function() order[#order + 1] = "plan" end
    ns.Geo.Recompute(nil, true)
    assert.are.same({ "snapshot", "plan" }, order)
  end)
end)

describe("FR-004 slices of 15 ms, refused while computing", function()
  it("pauses after 15 ms of a frame", function()
    local env, ns = M.session()
    local clock = 0
    env.debugprofilestop = function() return clock end
    local State, Geo = ns.State, ns.Geo
    for _, case in ipairs({ { 15, "dead" }, { 16, "suspended" } }) do
      clock = case[1]
      State.sliceStart = 0
      State.co = coroutine.create(function() Geo.Yield() end)
      coroutine.resume(State.co)
      assert.are.equal(case[2], coroutine.status(State.co))
    end
  end)
  it("refuses another computation and a change of the list while computing", function()
    local _, ns, log = M.session()
    log.fire("ADDON_LOADED", "ForeverQuestPlanner")
    local L = ns.L
    ns.State.computing = true
    assert.is_true(ns.CP.RefuseWhileComputing())
    assert.are.equal(1, M.chat(log, string.format(L["Computing the Roadbook (up to %d s), please wait…"], 30)))
    assert.is_true(ns.Geo.ListLocked())
    assert.are.equal(1, M.chat(log, L["The Roadbook is being computed: its list can be changed when it is ready."]))
  end)
end)
