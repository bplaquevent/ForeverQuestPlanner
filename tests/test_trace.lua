-- The session trace's store (specs/008-session-trace): entries, commands, actions, bound, warning, rotation.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

-- A login with the game's clock and date faked; `clock.t` moves the time.
local function Login(saved, after)
  local clock = { t = 1000 }
  local env, ns, log = H.session(saved, after)
  env.GetTime = function() return clock.t end
  env.date = function() return "2026-12-09 10:00:00" end
  env.UnitLevel = function() return 12 end
  env.UnitXP = function() return 0 end
  env.UnitXPMax = function() return 1000 end
  env.C_AddOns = { GetAddOnMetadata = function() return "0.4.0" end }
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  log.fire("PLAYER_LOGIN")
  return env, ns, log, clock
end

local function Fields(line)
  local t, kind, rest = line:match("^([^\t]*)\t([^\t]*)(.*)$")
  local f = {}
  for k, v in (rest or ""):gmatch("\t([^=\t]+)=([^\t]*)") do f[k] = v end
  return t, kind, f
end

local function Char(ns) return ns.Settings() end
local function Current(ns) return (Char(ns).trace or {}).current or {} end
local function Last(ns) local c = Current(ns) return c[#c] or "" end
local function Kinds(ns)
  local out = {}
  for _, l in ipairs(Current(ns)) do local _, k = Fields(l) out[#out + 1] = k end
  return table.concat(out, " ")
end

---------------------------------------------------------------------------
-- Commands and the Roadbook's entries (FR-005, FR-010)
---------------------------------------------------------------------------
do
  local env, ns, _, clock = Login()
  ns.Trace.Add("rb", { k = "focus", text = "a" })
  check("trace off: nothing recorded", #Current(ns) == 0)
  env.SlashCmdList.FOREVERQUESTPLANNER("trace on")
  check("trace on: a session mark then an on mark", Kinds(ns) == "session on")
  local _, _, s = Fields(Current(ns)[1])
  check("session mark: date, level, version", s.date == "2026-12-09 10:00:00" and s.level == "12"
    and s.version == "0.4.0")
  clock.t = 1012.34
  ns.Geo.Trace("focus", "step\t1")
  local t, kind, f = Fields(Last(ns))
  check("Roadbook entry: kind rb, k and text, time with one decimal, TAB replaced", kind == "rb"
    and f.k == "focus" and f.text == "step 1" and t == "12.3")
  check("Roadbook entry: k before text", Last(ns):match("\tk=focus\ttext=") ~= nil)
  ns.Geo.Trace("mark", "done: take 7", { key = "take:7" })
  _, kind, f = Fields(Last(ns))
  check("Roadbook entry of a step: its key", kind == "rb" and f.k == "mark" and f.step == "take:7"
    and Last(ns):match("\tk=mark\tstep=take:7\ttext=") ~= nil)
  env.SlashCmdList.FOREVERQUESTPLANNER("trace off")
  ns.Geo.Trace("focus", "b")
  check("trace off: an off mark, then nothing", Kinds(ns) == "session on rb rb act off")
  Char(ns).trace.previous = { "x" }
  env.SlashCmdList.FOREVERQUESTPLANNER("trace clear")
  check("trace clear: both traces emptied", #Current(ns) == 0 and #Char(ns).trace.previous == 0)
end

---------------------------------------------------------------------------
-- Actions (FR-004) and the plan of the steps (FR-005)
---------------------------------------------------------------------------
do
  local env, ns = Login()
  env.SlashCmdList.FOREVERQUESTPLANNER("trace on")
  ns.Trace.Action("objective", { step = "turnin:1" })
  local _, kind, f = Fields(Last(ns))
  check("action: act what=objective step=turnin:1", kind == "act" and f.what == "objective" and f.step == "turnin:1")
  ns.Geo.ShowStep = function() end
  ns.Geo.ClickStep({ key = "take:7", kind = "take", task = { id = 7 } })
  _, kind, f = Fields(Last(ns))
  check("action: a step clicked (panel or map pin)", kind == "act" and f.what == "step" and f.step == "take:7")
  ns.CP.ObjectiveClickUnsafe = function() end
  ns.CP.ObjectiveClick("LeftButton")
  _, kind, f = Fields(Last(ns))
  check("action: the Objective button", kind == "act" and f.what == "objective" and f.button == "LeftButton")
  ns.QuestDiag = function() end
  env.SlashCmdList.FOREVERQUESTPLANNER("quest some name")
  _, kind, f = Fields(Last(ns))
  check("action: a command, its first word only", kind == "act" and f.what == "cmd" and f.cmd == "quest"
    and not Last(ns):find("some"))
  ns.Geo.ApplyParams = function() end
  ns.Geo.SetParam({ key = "MOB_TIME", default = 30 }, 45)
  _, kind, f = Fields(Last(ns))
  check("action: a setting", kind == "act" and f.what == "setting" and f.key == "MOB_TIME" and f.value == "45")
  ns.Geo.RecallState = function() return nil end
  ns.Geo.Freeze({ { kind = "start", p = { c = 1, x = 0, y = 0 }, task = {} },
    { kind = "take", key = "take:7", at = 60, work = 10, p = { c = 1, x = 0, y = 0 }, task = {} },
    { kind = "turnin", key = "turnin:7", at = 300.5, work = 20, p = { c = 1, x = 5, y = 5 }, task = {} } },
    { count = 1 })
  local plans = {}
  for _, l in ipairs(Current(ns)) do
    local _, k, pf = Fields(l)
    if k == "plan" then plans[#plans + 1] = pf end
  end
  check("freeze: one plan entry per step", #plans == 2 and plans[1].i == "1" and plans[1].key == "take:7"
    and plans[1].kind == "take" and plans[1].at == "60" and plans[1].work == "10" and plans[2].at == "300.5")
end

---------------------------------------------------------------------------
-- Steps without a key: named by their index in the plan, plan written again when its steps change
---------------------------------------------------------------------------
do
  local env, ns = Login()
  env.SlashCmdList.FOREVERQUESTPLANNER("trace on")
  ns.Geo.RecallState = function() return nil end
  local travel = { kind = "travel", at = 0, work = 0, p = { c = 1, x = 0, y = 0 }, task = { title = "Fly to X" } }
  ns.Geo.Freeze({ { kind = "start", p = { c = 1, x = 0, y = 0 }, task = {} }, travel,
    { kind = "take", key = "take:7", at = 60, work = 10, p = { c = 1, x = 0, y = 0 }, task = { title = "q7" } } },
    { count = 1 })
  local named = {}
  for _, l in ipairs(Current(ns)) do
    local _, k, pf = Fields(l)
    if k == "plan" then named[#named + 1] = pf end
  end
  check("a step without key: its title in its plan entry; a step with a key: none", #named == 2
    and named[1].text == "Fly to X" and named[2].text == nil)
  ns.Geo.Trace("focus", "travel", travel)
  local _, kind, f = Fields(Last(ns))
  check("a step without key: its index in the plan", kind == "rb" and f.i == "1" and f.step == nil
    and Last(ns):match("\tk=focus\ti=1\ttext=") ~= nil)
  local fz = ns.Geo.Frozen()
  ns.Geo.Trace("mark", "done", fz.route[3])
  _, kind, f = Fields(Last(ns))
  check("a step with a key: its key and its index", kind == "rb" and f.step == "take:7" and f.i == "2")
  local n = #Current(ns)
  ns.Geo.SaveRoute()
  check("steps saved again, none removed or inserted: no plan entry", #Current(ns) == n)
  ns.Geo.RouteRemove(fz, 2)
  ns.Geo.SaveRoute()
  local plans = {}
  for i = n + 1, #Current(ns) do
    local _, k, pf = Fields(Current(ns)[i])
    if k == "plan" then plans[#plans + 1] = pf end
  end
  check("a step removed: the plan written again", #plans == 1 and plans[1].i == "1" and plans[1].key == "take:7")
  n = #Current(ns)
  ns.Geo.SaveRoute()
  check("then saved again unchanged: no plan entry", #Current(ns) == n)
end

---------------------------------------------------------------------------
-- The Roadbook list's buttons and the answers to the addon's questions (FR-004)
---------------------------------------------------------------------------
do
  local env, ns = Login()
  env.SlashCmdList.FOREVERQUESTPLANNER("trace on")
  ns.Geo.ChainQuests = function() return {} end
  ns.Geo.InCustom = function() return false end
  ns.Geo.CustomAdd = function() end
  ns.Geo.CustomAddList = function() end
  ns.Geo.CustomRemoveList = function() end
  ns.Geo.CustomToggle(7, "A quest")
  local _, kind, f = Fields(Last(ns))
  check("action: a quest added to the list", kind == "act" and f.what == "list" and f.q == "7" and f.add == "true")
  local add, remove = ns.Geo.CustomBulkButtons({ { id = 1 }, { id = 2 } })
  add.fn()
  _, kind, f = Fields(Last(ns))
  check("action: a category added", kind == "act" and f.what == "listall" and f.add == "true" and f.n == "2")
  remove.fn()
  _, _, f = Fields(Last(ns))
  check("action: a category removed", f.what == "listall" and f.add == "false")
  local called
  local def = ns.Trace.Popup("FQP_TEST", { OnAccept = function(_, d) called = d end })
  def.OnAccept(nil, "data")
  _, kind, f = Fields(Last(ns))
  check("answer: recorded, then the popup's own handler", kind == "act" and f.what == "answer"
    and f.popup == "FQP_TEST" and f.button == "accept" and called == "data")
  def.OnAlt()
  _, _, f = Fields(Last(ns))
  check("answer: the third button", f.button == "alt")
  def.OnCancel(nil, nil, "clicked")
  _, _, f = Fields(Last(ns))
  check("answer: cancel clicked, no reason", f.button == "cancel" and f.reason == nil)
  def.OnCancel(nil, nil, "timeout")
  _, _, f = Fields(Last(ns))
  check("answer: cancel by something else, its reason", f.button == "cancel" and f.reason == "timeout")
  local wrapped = true
  for name, d in pairs(env.StaticPopupDialogs) do
    if name:match("^FQ") and not d.OnCancel then wrapped = false end
  end
  check("every popup of the addon recorded", wrapped and env.StaticPopupDialogs.FQP_EMPTY ~= nil)
end

---------------------------------------------------------------------------
-- Bound, warning, rotation, stats (FR-007 to FR-009, SC-002, SC-003)
---------------------------------------------------------------------------
do
  local env, ns, log = Login(nil, { ["QuestLog.lua"] = function(n) n.Snapshot = function() end end })
  ns.K.TRACE_MAX = 50 -- warning at 40, 5 dropped at once
  env.SlashCmdList.FOREVERQUESTPLANNER("trace on") -- 2 entries
  for i = 3, 39 do ns.Trace.Add("x", { i = i }) end
  check("below 80 %: no window", #log.popups == 0)
  ns.Trace.Add("x", { i = 40 })
  check("80 % reached: the window once", #log.popups == 1 and log.popups[1] == "FQP_TRACE_FULL")
  ns.Trace.Add("x", { i = 41 })
  check("past 80 %: not again", #log.popups == 1)
  for i = 42, 50 do ns.Trace.Add("x", { i = i }) end
  check("at the maximum: nothing dropped, no window", #Current(ns) == 50 and #log.popups == 1)
  ns.Trace.Add("x", { i = 51 })
  local _, kind, f = Fields(Last(ns))
  local _, _, first = Fields(Current(ns)[1])
  check("past the maximum: the oldest 5 dropped at once, a mark", #Current(ns) == 47 and kind == "dropped"
    and f.n == "5" and first.i == "6")
  check("the window shown before the first drop, and again at the drop", #log.popups == 2)
  ns.Trace.Add("x", { i = 52 })
  check("after the drop: no window at each entry", #log.popups == 2)
  local popup = env.StaticPopupDialogs.FQP_TRACE_FULL
  popup.OnAccept()
  check("the window's button reloads", log.reloads == 1 and popup.button1 ~= nil and popup.button2 ~= nil)
  _, kind, f = Fields(Last(ns))
  check("the window's answer recorded", kind == "act" and f.what == "answer" and f.popup == "FQP_TRACE_FULL")
  log.fire("PLAYER_LOGOUT")
  _, kind, f = Fields(Last(ns))
  check("logout: a stats mark", kind == "stats" and tonumber(f.n) and tonumber(f.n) > 0 and tonumber(f.ms) ~= nil)
end

do
  local function Saved(n, on)
    local cur = {}
    for i = 1, n do cur[i] = i .. ".0\tx\ti=" .. i end
    return { ForeverQuestPlannerSettings = { dataVersion = 3, chars = { ["Test-Realm"] = { traceOn = on,
      trace = { current = cur, previous = { "old" } } } } } }
  end
  local after = { ["Trace.lua"] = function(ns) ns.K.TRACE_MAX = 20 end }
  local _, ns = Login(Saved(17, true), after)
  local tr = Char(ns).trace
  check("load after a full session: rotated", #tr.previous == 17 and Kinds(ns) == "rotate session")
  _, ns = Login(Saved(5, true), after)
  tr = Char(ns).trace
  local _, kind, f = Fields(tr.current[6])
  check("load after a short session: kept, a reload mark", #tr.previous == 1 and #tr.current == 7
    and kind == "reload" and f.n == "5" and Kinds(ns):match("session$"))
  _, ns = Login(Saved(17, nil), after)
  tr = Char(ns).trace
  check("trace off: rotated by the same rule, no session mark", #tr.previous == 17 and #tr.current == 0)
end

finish()
