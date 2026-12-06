-- Following and adapting the Roadbook: automatic updates, places found empty, steps on the spot,
-- failed computations, ways back, questions, reload.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

-- A session whose timers wait for tick(), with the places and prerequisites given by the test.
local function session()
  local data, pos = {}, { c = 0, x = 0, y = 0 }
  local posKnown, geoReady = true, true
  local hooks = {}
  local files = H.files()
  local function before(file, fn)
    for i, f in ipairs(files) do
      if f == file then hooks[files[i - 1]] = fn end
    end
  end
  before("Geo.lua", function(ns)
    ns.QGet = function(_, id, key) return data[id] and data[id][key] end
    ns.IsInLog, ns.IsCompleted = function() return false end, function() return false end
  end)
  before("Roadbook.lua", function(ns)
    ns.PlayerPos = function() if posKnown then return pos end end
    ns.GeoReady = function() return geoReady end
    ns.Snapshot = function() end
  end)
  before("Custom.lua", function(ns)
    ns.QuestPrereqs = function(id) local d = data[id] or {} return d.group or {}, d.single or {} end
  end)
  local env, ns, log = H.session(nil, hooks)
  log.fire("ADDON_LOADED", "ForeverQuestPlanner") -- the saved variables loaded
  local timers = {}
  env.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
  env.StaticPopup_Show = function(which, text, _, d)
    log.popups[#log.popups + 1] = { which = which, text = text, data = d }
    return {}
  end
  env.date = function() return "12:00" end
  env.UnitLevel = function() return 30 end
  local Geo, CP = ns.Geo, ns.CP
  Geo.RecallState = function() return {} end
  Geo.Trace = function() end
  Geo.MapSync = function() end
  Geo.SyncQuestLogButton = function() end
  Geo.ZoneIdAt = function() return nil end
  CP.StepLine = function() return "" end
  CP.RefreshButton = function() end
  return { env = env, ns = ns, Geo = Geo, CP = CP, State = ns.State, log = log, data = data,
    pos = pos,
    setPosKnown = function(v) posKnown = v end,
    setGeoReady = function(v) geoReady = v end,
    tick = function()
      local due = timers
      timers = {}
      for _, fn in ipairs(due) do fn() end
    end }
end

local function step(kind, id, x, extra)
  local s = { kind = kind, p = { c = 0, x = x, y = 0 }, task = { id = id, title = "q" .. tostring(id) }, work = 1,
    key = kind .. ":" .. tostring(id) .. "@" .. x }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

local function freeze(Geo, ...)
  local route, levels = { { kind = "start", p = { c = 0, x = 0, y = 0 } } }, { 30 }
  for _, s in ipairs({ ... }) do
    route[#route + 1] = s
    levels[#levels + 1] = 30
  end
  Geo.Freeze(route, { count = 1, xp = 0, total = 0, levels = levels, custom = true })
  return route
end

-- 1. an automatic update marks the step followed when it was asked
do
  local t = session()
  local CP, Geo = t.CP, t.Geo
  local followed, marked = nil, {}
  CP.CurrentFocus = function() return followed end
  Geo.MarkDone = function(s) marked[#marked + 1] = s end
  CP.FocusNext = function() end
  local a, b = step("turnin", 1, 0), step("take", 2, 0)
  followed = a
  CP.AutoUpdate("done")
  followed = b -- a computation ended meanwhile: the focus moved on
  t.tick()
  check("another step followed a second later: not marked", #marked == 0)
  followed = a
  CP.AutoUpdate("done")
  local again = step("turnin", 1, 0)
  followed = again
  t.tick()
  check("the same step in the new plan: marked", #marked == 1 and marked[1] == again)
end

-- 2. a place found empty is not proposed again
do
  local t = session()
  local Geo, CP = t.Geo, t.CP
  local places = { { c = 0, x = 0, y = 0 }, { c = 0, x = 1000, y = 0 }, { c = 0, x = 2000, y = 0 } }
  t.data[7] = { startedBy = { { 40 }, {}, {} } }
  Geo.startPlaces = { [7] = places }
  Geo.MarkDone = function() end
  CP.FocusNext = function() end
  CP.SkipStep(step("take", 7, 1000, { search = { i = 2, n = 3 } })) -- "Not here"
  local left = Geo.StartPlaces(7, t.pos)
  check("place found empty left out", left and #left == 2 and left[1].x == 0 and left[2].x == 2000)
  check("saved for after a reload", t.ns.Settings().dismissedPlaces[7][1].x == 1000)
  Geo.DismissPlace(7, places[1])
  Geo.DismissPlace(7, places[3])
  check("every place found empty: all to check again", #Geo.StartPlaces(7, t.pos) == 3)
  Geo.DismissPlace(7, places[1])
  CP.GiverFound = function() return true end
  t.log.fire("QUEST_ACCEPTED", 7)
  check("quest picked up: forgotten", #Geo.StartPlaces(7, t.pos) == 3)
  Geo.DismissPlace(7, places[1])
  t.ns.Settings().custom = { list = { { id = 7 } } }
  Geo.CustomRemove(7, true)
  check("quest out of the list: forgotten", #Geo.StartPlaces(7, t.pos) == 3)
end

-- 3. steps on the spot first: the place nearby alone, not every place of the quest giver
do
  local t = session()
  local RS = t.ns.RouteSolver
  local function take(id, x, key, extra)
    local st = { kind = "take", quest = id, points = { { c = 0, x = x, y = 0 } }, key = key }
    for k, v in pairs(extra or {}) do st[k] = v end
    return st
  end
  local q = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
  local P = RS.Plan.Prepare(dofile("tests/solver/support.lua").facts({ quests = { [7] = q, [8] = q },
    steps = { take(8, 3000, "other"), take(7, 50, "near", { place = 1, places = 2 }),
      take(7, 5000, "far", { place = 2, places = 2 }) } }))
  local rules = {}
  for _, r in ipairs(t.Geo.ApplyNearFirst(P, { keys = { near = true } })) do rules[#rules + 1] = r[1] .. ">" .. r[2] end
  table.sort(rules)
  check("one place first: " .. table.concat(rules, " "), table.concat(rules, " ") == "near>far near>other")
end

-- 4. the alternative prerequisite already in the list is the one kept
do
  local t = session()
  t.data[10] = { single = { 11, 12 } }
  t.ns.Settings().custom = { list = { { id = 12 } } }
  local pre = t.Geo.MissingPrereqs(10)
  check("the alternative in the list", #pre == 1 and pre[1] == 12)
end

-- 5. steps on the spot first: only steps the order rules of the plan allow
do
  local function nearby(prereqs, ...)
    local t = session()
    local CP, Geo = t.CP, t.Geo
    for id, p in pairs(prereqs) do t.data[id] = { group = p } end
    local route = freeze(Geo, ...)
    local asked = 0
    Geo.Tracking = function() return true end
    Geo.ServicePending = function() return nil end
    CP.StepDone = function() return false end
    CP.Busy = function() return false end
    CP.Replan = function(_, opts) asked = asked + 1 return true, opts end
    CP.NearbyCheck()
    return asked, route
  end
  local asked = nearby({ [2] = { 1 } }, step("turnin", 1, 3000), step("take", 2, 20))
  check("follow-up before its prerequisite is turned in: nothing computed", asked == 0)
  asked = nearby({}, step("turnin", 1, 3000), step("take", 2, 20))
  check("a step possible now: computed", asked == 1)
  local dungeon = { kind = "dungeon", p = { c = 0, x = 3000, y = 0 }, work = 1,
    task = { title = "d", members = { { kind = "obj", task = { id = 3 } } } } }
  asked = nearby({}, step("take", 9, 3000), dungeon, step("turnin", 3, 20))
  check("turn-in before an objective in an instance: nothing computed", asked == 0)
end

-- 6. after a reload, steps share a task only when it was the same
do
  local t = session()
  local Geo = t.Geo
  local old = { id = 1, title = "A", xp = 100 }
  local new = { id = 1, title = "A", xp = 250, orderWarn = true, tags = { "x" } }
  local take = { kind = "take", p = { c = 0, x = 1, y = 1 }, task = old, work = 1, done = true }
  local obj = { kind = "obj", p = { c = 0, x = 2, y = 2 }, task = new, work = 1 }
  local turnin = { kind = "turnin", p = { c = 0, x = 3, y = 3 }, task = new, work = 1 }
  old.stops, new.stops = { take }, { obj }
  local tasks, out = {}, {}
  for i, s in ipairs({ take, obj, turnin }) do out[i] = Geo.DeserializeStep(Geo.SerializeStep(s), tasks) end
  check("the new plan's figures and warning", out[3].task.xp == 250 and out[3].task.orderWarn == true)
  check("same task: shared, with its first step", out[2].task == out[3].task and out[3].task.stops[1] == out[2])
  check("the history keeps its own", out[1].task ~= out[3].task and out[1].task.xp == 100)
end

-- 7. a computation failed after a change of the list: the quests taken out leave the plan
do
  local t = session()
  local Geo, CP = t.Geo, t.CP
  CP.StepDone = function(s) return s.done == true end
  t.ns.Settings().custom = { list = { { id = 1 } } }
  local boat = { kind = "travel", p = { c = 0, x = 1, y = 0 }, task = { title = "boat" }, work = 1 }
  local kept = { kind = "travel", p = { c = 0, x = 2, y = 0 }, task = { title = "kept" }, work = 1 }
  local visit = { kind = "dungeon", p = { c = 0, x = 3, y = 0 }, work = 1,
    task = { title = "visit", members = { { kind = "obj", task = { id = 2 } }, { kind = "obj", task = { id = 1 } } } } }
  freeze(Geo, step("take", 2, 0, { done = true }), boat, step("obj", 2, 10), kept, step("take", 1, 20), visit,
    step("turnin", 2, 30))
  Geo.RequestPlan = function(cb) cb(nil, "no") end
  t.State.computing = true
  Geo.Recompute(nil, true)
  local titles = {}
  for i = 2, #Geo.Frozen().route do titles[#titles + 1] = Geo.Frozen().route[i].task.title end
  check("steps and transports of the quest taken out gone, history kept", table.concat(titles,
    " ") == "q2 kept q1 visit")
  check("saved", #t.ns.Settings().roadbook.steps == 4)
end

-- 8. a state of the ways back already computed without success is not computed again
do
  local t = session()
  local Geo, CP = t.Geo, t.CP
  local saved = { bind = "a", src = {} }
  local now = { bind = "b", src = {} }
  local asked = 0
  Geo.Frozen = function() return { route = { {}, { kind = "fm" } } } end
  Geo.FrozenRec = function() return { recall = saved } end
  Geo.RecallState = function() return now end
  CP.StepDone = function() return false end
  CP.Replan = function() asked = asked + 1 return true end
  CP.RecallCheck()
  CP.RecallCheck()
  check("failed computation: asked once", asked == 1)
  now = { bind = "c", src = {} }
  CP.RecallCheck()
  check("another change: asked again", asked == 2)
  now = saved
  CP.RecallCheck()
  now = { bind = "c", src = {} }
  CP.RecallCheck()
  check("back to the saved state, then changed: asked again", asked == 3)
end

-- 9. two quests abandoned: one question after the other
do
  local t = session()
  local Geo, CP, popups = t.Geo, t.CP, t.log.popups
  Geo.Frozen = function() return { route = { {} } } end
  Geo.InCustom = function() return true end
  Geo.CustomList = function() return {} end
  CP.QuestRemoved(1)
  CP.QuestRemoved(2)
  check("one window at a time", #popups == 1 and popups[1].data.id == 1)
  t.State.computing = true -- the answer started a computation
  t.env.StaticPopupDialogs.FQP_QUEST_ABANDONED.OnHide()
  t.tick()
  check("next question waits for the computation", #popups == 1)
  t.State.computing = nil
  t.tick()
  check("then it is asked", #popups == 2 and popups[2].data.id == 2)
end

-- 9b. abandoned quests leave the list until answered: no computation can plan them meanwhile
do
  local function setup(list, prereqsOf)
    local t = session()
    local Geo, CP = t.Geo, t.CP
    for id, single in pairs(prereqsOf or {}) do t.data[id] = { group = single } end
    t.ns.Settings().custom = { list = list }
    Geo.Frozen = function() return { route = { {} } } end
    Geo.HasRoadbook = function() return true end
    Geo.CustomSetList = function(l) t.ns.Settings().custom.list = l end
    t.replans, t.changes = {}, {}
    CP.Replan = function() t.replans[#t.replans + 1] = t.ids() return true end
    Geo.CustomChanged = function() t.changes[#t.changes + 1] = t.ids() end
    CP.ScheduleRecallCheck = function() end
    CP.AutoAddAccepted = function() end
    CP.GiverFound = function() return false end
    function t.ids()
      local out = {}
      for _, e in ipairs(t.ns.Settings().custom.list) do out[#out + 1] = e.id .. (e.pre and ("<" .. e.pre) or "") end
      return table.concat(out, " ")
    end
    -- the answer to the window shown: "remove" or "again"; then the window closes
    function t.answer(what)
      local d = t.env.StaticPopupDialogs.FQP_QUEST_ABANDONED
      local data = t.log.popups[#t.log.popups].data
      if what == "remove" then d.OnAccept(nil, data) else d.OnCancel(nil, data) end
      d.OnHide()
      t.tick()
    end
    return t
  end
  local function abc() return { { id = 1 }, { id = 2 }, { id = 3 } } end

  local t = setup(abc())
  t.CP.QuestRemoved(1)
  t.CP.QuestRemoved(2)
  check("abandoned: out of the list at once, even before its question", t.ids() == "3")
  check("nothing computed before an answer", #t.replans == 0 and #t.changes == 0)
  t.answer("remove")
  check("first removed: the computation does not have the other one", t.changes[1] == "3" and #t.changes == 1)
  t.answer("again")
  check("second picked up again: back in the list, then computed", t.ids() == "2 3" and t.replans[1] == "2 3")

  for _, case in ipairs({ { 1, 2, "again", "again" }, { 2, 1, "again", "again" }, { 1, 3, "again", "again" } }) do
    t = setup(abc())
    t.CP.QuestRemoved(case[1])
    t.CP.QuestRemoved(case[2])
    t.answer(case[3])
    t.answer(case[4])
    check("both picked up again, abandoned " .. case[1] .. " then " .. case[2] .. ": order kept: " .. t.ids(),
      t.ids() == "1 2 3")
  end

  -- prerequisite 5, added for 1, also needed by 2
  local function shared() return { { id = 5, pre = 1 }, { id = 1 }, { id = 2 } } end
  local needs = { [1] = { 5 }, [2] = { 5 } }
  t = setup(shared(), needs)
  t.CP.QuestRemoved(1)
  check("prerequisite kept for the other quest", t.ids() == "5<2 2")
  t.answer("again")
  check("picked up again: its prerequisite its own again: " .. t.ids(), t.ids() == "5<1 1 2")
  t = setup(shared(), needs)
  t.CP.QuestRemoved(1)
  t.CP.QuestRemoved(2)
  check("both abandoned: the shared prerequisite leaves too", t.ids() == "")
  t.answer("again")
  t.answer("remove")
  check("first picked up again: back with its prerequisite: " .. t.ids(), t.ids() == "5<1 1")

  t = setup({ { id = 1 } })
  t.CP.QuestRemoved(1)
  t.Geo.HasRoadbook = function() return false end
  t.CP.Replan = function() return false end
  t.answer("again")
  check("only quest, no Roadbook left: computed through the list", t.ids() == "1" and t.changes[1] == "1")

  t = setup(abc())
  t.CP.QuestRemoved(1)
  t.State.computing = true -- started while the question was shown
  t.env.StaticPopupDialogs.FQP_QUEST_ABANDONED.OnCancel(nil, t.log.popups[1].data)
  check("answered during a computation: in the list at once", t.ids() == "1 2 3" and #t.replans == 0)
  t.State.computing = nil
  t.tick()
  check("computed once it is over", #t.replans == 1)

  t = setup(abc())
  t.CP.QuestRemoved(1)
  t.log.fire("QUEST_ACCEPTED", 1)
  check("picked up again before the answer: back in the list", t.ids() == "1 2 3" and #t.changes == 1)

  t = setup(abc())
  t.CP.QuestRemoved(1)
  t.Geo.MapOwner = function() return nil end
  t.CP.TrackOff = function() end
  t.CP.DoEmpty()
  t.answer("again")
  check("Roadbook emptied meanwhile: nothing comes back", t.ids() == "")
end

-- 10. a computation given up or the Roadbook emptied leaves nothing under way
do
  local t = session()
  local Geo, CP = t.Geo, t.CP
  Geo.CustomSetList = function() end
  Geo.MapOwner = function() return nil end
  CP.TrackOff = function() end
  t.State.computing = true
  CP.DoEmpty()
  check("emptied", t.State.computing == nil)
end

-- 11. an error of OpenMap while drawing is told
do
  local t = session()
  local Geo = t.Geo
  t.ns.OM.FromYards = function() error("broken FromYards") end
  t.ns.OM.AddPath = function() end
  Geo.WalkWay = function() return 1, { { c = 0, x = 1, y = 1 } } end
  Geo.MapWalk({}, 0, 0, { c = 0, x = 0, y = 0 }, { c = 0, x = 9, y = 9 }, 1, 1)
  check("told in the chat", table.concat(t.log.chat, " "):find("broken FromYards", 1, true) ~= nil)
end

-- 12. the tracking is automatic: a computed Roadbook is followed, unless the player paused it
do
  local t = session()
  local Geo, CP, State = t.Geo, t.CP, t.State
  local focus, computed, fail = nil, 0, false
  local plan = { step("take", 1, 10), step("turnin", 1, 20) }
  CP.CurrentFocus = function() return focus end
  CP.ClearFocus = function() focus = nil end
  CP.FocusNext = function() focus = Geo.Frozen().route[2] end
  CP.StopFocus = function() focus = nil end
  CP.StepDone = function() return false end
  CP.Busy = function() return false end
  CP.RefuseWhileComputing = function() return State.computing == true end
  Geo.ServicePending = function() return nil end
  t.ns.Settings().custom = { list = { { id = 1 } } }
  t.env.GetTime = function() return 0 end
  Geo.RequestPlan = function(cb)
    computed = computed + 1
    if fail then return cb(nil, "no") end
    cb({ { kind = "start", p = { c = 0, x = 0, y = 0 } }, plan[1], plan[2] }, nil,
      { count = 1, xp = 0, total = 0, levels = { 30, 30, 30 }, custom = true })
  end

  CP.Recompute(true)
  check("first computation: followed at once, computed once", focus ~= nil and computed == 1)
  CP.Pause()
  check("paused: not followed, the pause saved", focus == nil and t.ns.Settings().trackingPaused == true)
  CP.Recompute(true) -- the list changed
  check("paused, list changed: computed, still paused", computed == 2 and focus == nil and Geo.Paused())
  check("paused: not computed again by itself", CP.Replan("x ") == false and computed == 2)
  check("paused: the Recompute icon computes, the pause stays", CP.Replan("x ", nil, true) and computed == 3
    and focus == nil)
  CP.DoTrackOn()
  check("turned on again: computed and followed", computed == 4 and focus ~= nil and not Geo.Paused())

  -- login: the followed step is lost
  focus = nil
  CP.Resume()
  check("login: computed from here and followed", computed == 5 and focus ~= nil)
  CP.Resume()
  check("already followed: nothing", computed == 5)
  focus = nil
  Geo.SetPaused(true)
  CP.Resume()
  check("login while paused: nothing", computed == 5 and focus == nil)
  Geo.SetPaused(false)
  CP.Busy = function() return true end
  CP.Resume()
  check("login in flight or fight: waits", computed == 5 and focus == nil)
  CP.Busy = function() return false end
  t.tick()
  check("then resumes", computed == 6 and focus ~= nil)
  focus, fail = nil, true
  CP.Resume()
  check("computation failed: the saved Roadbook is followed", computed == 7 and focus ~= nil)
  focus, fail = nil, false
  CP.StepDone = function() return true end
  CP.Resume()
  check("finished Roadbook: nothing", computed == 7 and focus == nil)

  CP.StepDone = function() return false end
  CP.Pause()
  Geo.CustomSetList = function() end
  Geo.MapOwner = function() return nil end
  CP.DoEmpty()
  check("emptied: the pause lifted", not Geo.Paused() and t.ns.Settings().trackingPaused == nil)
  CP.Recompute(true)
  check("the next Roadbook is followed", computed == 8 and focus ~= nil)

  -- the "Tracking" box shows the setting, also while no step is followed yet (login, computation)
  focus = nil
  local function on() return Geo.TrackingOn and Geo.TrackingOn() end
  check("box checked before a step is followed", on() == true)
  if CP.ToggleTracking then CP.ToggleTracking() end
  check("a click then pauses", Geo.Paused() and computed == 8)
  check("paused: box unchecked", on() == false)
  if CP.ToggleTracking then CP.ToggleTracking() end
  check("a click turns it on again: computed and followed", not Geo.Paused() and computed == 9 and focus ~= nil)
  CP.StepDone = function() return true end
  check("finished Roadbook: box unchecked", on() == false)
end

-- 14. a computation left pending (specs/002-roadbook-pending-compute)
local WAIT = "Le Roadbook sera calculé dès que votre position sera de nouveau connue."
local NOPOS = "Position inconnue (en instance ou carte indisponible)."

local function msgs(t, text)
  local n = 0
  for _, line in ipairs(t.log.chat) do
    if line:find(text, 1, true) then n = n + 1 end
  end
  return n
end

-- A session with the stubs of case 12 and a list of one quest (none when list is false). p.mode: what the
-- computation gives ("ok", "nopos": failed for want of a position, "other": failed for another cause).
local function pending(list)
  local t = session()
  local Geo, CP, State = t.Geo, t.CP, t.State
  local p = { computed = 0, mode = "ok", shown = 0 }
  local plan = { step("take", 1, 10), step("turnin", 1, 20) }
  CP.CurrentFocus = function() return p.focus end
  CP.ClearFocus = function() p.focus = nil end
  CP.FocusNext = function()
    local fz = Geo.Frozen()
    p.focus = fz and fz.route[2] or nil
  end
  CP.StopFocus = function() p.focus = nil end
  CP.StepDone = function() return false end
  CP.Busy = function() return false end
  CP.RefuseWhileComputing = function() return State.computing == true end
  CP.ShowActive = function() p.shown = p.shown + 1 end
  Geo.ServicePending = function() return nil end
  t.env.GetTime = function() return 0 end
  if list ~= false then t.ns.Settings().custom = { list = { { id = 1 } } } end
  Geo.RequestPlan = function(cb)
    p.computed = p.computed + 1
    if p.mode == "nopos" then return cb(nil, NOPOS, { noPosition = true }) end
    if p.mode == "other" then return cb(nil, "no") end
    cb({ { kind = "start", p = { c = 0, x = 0, y = 0 } }, plan[1], plan[2] }, nil,
      { count = 1, xp = 0, total = 0, levels = { 30, 30, 30 }, custom = true })
  end
  return t, p
end

local function due(t) return t.CP.ComputePending ~= nil and t.CP.ComputePending() end

-- 14a. the pending state: its cause, when it starts and ends
do
  local _, ns = H.session(nil, { ["Route.lua"] = function(n) n.PlayerPos = function() return nil end end })
  local r, err, info = ns.Geo.PlanCustom()
  check("14a no position: the computation says so", r == nil and info ~= nil and info.noPosition == true
    and err == ns.L["Unknown position (in an instance or map unavailable)."])

  local t, p = pending()
  p.mode = "nopos"
  t.CP.Recompute(true)
  check("14a failed for want of a position: pending", t.State.computePending == true and due(t))
  check("14a told once", msgs(t, NOPOS) == 1 and msgs(t, WAIT) == 1)
  t.ns.Settings().custom = nil
  check("14a empty list: not due, even pending", t.State.computePending == true and not due(t))

  t = pending()
  check("14a list without a Roadbook: due", due(t))
  freeze(t.Geo, step("take", 1, 10))
  check("14a list with a Roadbook: not due", t.CP.ComputePending ~= nil and not due(t))

  t, p = pending()
  p.mode = "other"
  t.State.computePending = true
  t.CP.Recompute(true)
  check("14a failed for another cause: not pending, not told", t.State.computePending == nil and msgs(t, WAIT) == 0)

  t, p = pending()
  t.State.computePending = true
  t.CP.Recompute(true)
  check("14a computed: not pending, followed", t.State.computePending == nil and p.focus ~= nil)

  t = pending()
  t.State.computePending = true
  t.Geo.CustomSetList = function() end
  t.Geo.MapOwner = function() return nil end
  t.CP.DoEmpty()
  check("14a Empty: not pending", t.State.computePending == nil)

  t = pending()
  t.State.computePending = true
  t.ns.Settings().custom = { list = {} }
  t.Geo.CustomChanged()
  check("14a list emptied: not pending", t.State.computePending == nil)
end

-- 14b. computed again once the position is back (US1)
do
  local t, p = pending()
  t.setPosKnown(false)
  p.mode = "nopos"
  t.CP.Recompute(true)
  p.mode = "ok"
  t.tick()
  check("14b no position yet: waits", p.computed == 1 and msgs(t, WAIT) == 1 and msgs(t, NOPOS) == 1)
  t.tick()
  check("14b still no position: silent", p.computed == 1 and msgs(t, WAIT) == 1 and msgs(t, NOPOS) == 1)
  t.setPosKnown(true)
  t.tick()
  check("14b position back: computed and followed", p.computed == 2 and p.focus ~= nil
    and t.State.computePending == nil)

  t, p = pending()
  t.Geo.SetPaused(true)
  t.setPosKnown(false)
  p.mode = "nopos"
  t.CP.Recompute(true)
  p.mode = "ok"
  t.setPosKnown(true)
  t.tick()
  check("14b paused: computed, not followed, still paused", p.computed == 2 and p.focus == nil and t.Geo.Paused())

  t, p = pending()
  freeze(t.Geo, step("take", 1, 10))
  p.focus = t.Geo.Frozen().route[2]
  local was = p.focus
  t.setPosKnown(false)
  p.mode = "nopos"
  t.CP.Recompute(true)
  check("14b former Roadbook: still followed", p.focus == was)
  p.mode = "ok"
  t.setPosKnown(true)
  t.tick()
  check("14b position back: computed again", p.computed == 2)

  t, p = pending()
  t.setPosKnown(false)
  p.mode = "nopos"
  for _ = 1, 3 do t.CP.Recompute(true) end
  check("14b each request told", p.computed == 3 and msgs(t, NOPOS) == 3 and msgs(t, WAIT) == 3)
  p.mode = "ok"
  t.setPosKnown(true)
  t.tick()
  check("14b one timer: computed once", p.computed == 4)

  t, p = pending()
  t.CP.Busy = function() return true end
  p.mode = "nopos"
  t.CP.Recompute(true)
  p.mode = "ok"
  t.tick()
  check("14b busy: waits", p.computed == 1)
  t.CP.Busy = function() return false end
  t.tick()
  check("14b then computed", p.computed == 2)
end

-- 14c. the Objective button starts a pending computation (US2)
do
  local t, p = pending()
  t.CP.ObjectiveClickUnsafe("LeftButton")
  check("14c click, list without a Roadbook: computed and followed", p.computed == 1 and p.focus ~= nil
    and p.shown == 0)

  t, p = pending()
  t.Geo.SetPaused(true)
  t.CP.ObjectiveClickUnsafe("LeftButton")
  check("14c paused: computed, followed, pause lifted", p.computed == 1 and p.focus ~= nil and not t.Geo.Paused())

  t, p = pending()
  t.setPosKnown(false)
  p.mode = "nopos"
  t.CP.ObjectiveClickUnsafe("LeftButton")
  t.CP.ObjectiveClickUnsafe("LeftButton")
  check("14c no position: told again on each click", p.computed == 2 and msgs(t, WAIT) == 2)

  t, p = pending(false)
  t.CP.ObjectiveClickUnsafe("LeftButton")
  check("14c empty list: the window opens", p.shown == 1 and p.computed == 0)

  t, p = pending()
  t.State.computing = true
  t.CP.ObjectiveClickUnsafe("LeftButton")
  check("14c computing: nothing new", p.computed == 0)
end

-- 14d. a list without a Roadbook computed at login (US3)
do
  local t, p = pending()
  t.CP.Resume()
  check("14d list without a Roadbook: computed and followed", p.computed == 1 and p.focus ~= nil)

  t, p = pending()
  t.setPosKnown(false)
  local lines = #t.log.chat
  t.CP.Resume()
  check("14d no position: waits silently", p.computed == 0 and #t.log.chat == lines)
  t.setPosKnown(true)
  t.tick()
  check("14d position known: computed", p.computed == 1)

  t, p = pending()
  p.mode = "other"
  t.CP.Resume()
  t.tick()
  check("14d failed for another cause: not retried by itself", p.computed == 1)

  t, p = pending()
  t.setGeoReady(false)
  t.CP.Resume()
  check("14d map not ready: waits", p.computed == 0)
  t.setGeoReady(true)
  t.tick()
  check("14d map ready: computed", p.computed == 1)
end

-- 13. the login asks for the Roadbook to be resumed
do
  local asked = 0
  local _, ns, log = H.session(nil, { ["ObjectiveButton.lua"] = function() end })
  ns.CP.ScheduleResume = function() asked = asked + 1 end
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  log.fire("PLAYER_LOGIN")
  check("resumed after the login", asked == 1)
end

finish()
