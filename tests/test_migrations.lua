-- Saved data migrations: the engine (Migrations.lua alone), then the login, a failed migration, data of a
-- newer version and the test bench captures, through the real files (tests/harness.lua).
-- The engine is checked with the test steps TS below, put into ns.Migrations once Migrations.lua is loaded; the
-- steps shipped are checked apart (Shipped).
local H = dofile("tests/harness.lua")
local check, finish = H.checker()

-- Deep equality of two values.
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do
    if not same(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

-- The test steps (TS): settings 1 -> 2 -> 3, questLogs 1 -> 2. fail: the set whose last step raises.
local function TS(M, fail)
  M.sets.settings.steps = {
    function(d) d.moved = d.old; d.old = nil end,
    fail == "settings" and function() error("boom") end or function(d) d.count = (d.count or 0) + 1 end,
  }
  M.sets.questLogs.steps = { fail == "questLogs" and function() error("boom") end or function(d) d.mark = true end }
end

---------------------------------------------------------------------------
-- Shipped steps: settings 1 -> 2 (specs/004-solver-rewrite FR-029)
---------------------------------------------------------------------------
do
  local ns = {}
  assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
  local M = ns.Migrations
  local step = { kind = "take", at = 10, task = { id = 7, title = "Q", levelWarn = true, reqLevel = 40 } }
  local d = { dataVersion = 1, chars = { ["A-R"] = { roadbook = { steps = { step, { kind = "travel", task = {} } },
    info = { count = 1 } } }, ["B-R"] = { custom = { list = {} } } } }
  local out = M.Run("settings", d)
  local rb = out.chars["A-R"].roadbook
  check("settings 1 -> 2: levelWarn removed, the steps kept", out.dataVersion == M.Current("settings")
    and #rb.steps == 2 and rb.steps[1].task.levelWarn == nil and rb.steps[1].task.reqLevel == 40
    and rb.steps[1].at == 10 and rb.steps[1].key == nil and rb.info.count == 1 and step.task.levelWarn == true)
  check("settings 1 -> 2: a character without a Roadbook kept", same(out.chars["B-R"], { custom = { list = {} } }))
end

-- Shipped step settings 2 -> 3 (specs/008-session-trace FR-011): the former trace becomes the previous one.
do
  local ns = {}
  assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
  local M = ns.Migrations
  local d = { dataVersion = 2, chars = { ["A-R"] = { traceOn = true, roadbookTrace = { "01/12 10:00:00 focus x" } },
    ["B-R"] = { custom = { list = {} } } } }
  local out = M.Run("settings", d)
  local a = out.chars["A-R"]
  check("settings 2 -> 3: the former trace kept as the previous one", M.Current("settings") == 3
    and out.dataVersion == 3 and a.roadbookTrace == nil and a.traceOn == true and type(a.trace) == "table"
    and same(a.trace.previous, { "01/12 10:00:00 focus x" }) and same(a.trace.current, {}))
  check("settings 2 -> 3: a character without a trace gets none", same(out.chars["B-R"], { custom = { list = {} } }))
end

---------------------------------------------------------------------------
-- Engine
---------------------------------------------------------------------------
local function Engine(fail)
  local ns = {}
  assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
  TS(ns.Migrations, fail)
  return ns.Migrations
end

do
  local M = Engine()
  check("current versions", M.Current("settings") == 3 and M.Current("questLogs") == 2
    and M.Current("capture") == 6)
  check("version absent: the first", M.Version("settings", {}) == 1)
  check("version read", M.Version("settings", { dataVersion = 2 }) == 2)
  for _, v in ipairs({ 0, -1, 1.5, "2" }) do
    check("version invalid: " .. tostring(v), M.Version("settings", { dataVersion = v }) == nil)
  end
  check("capture: field version, first 2", M.sets.capture.field == "version" and M.sets.capture.first == 2)
  check("capture below the first: the first", M.Version("capture", { version = 1 }) == 2
    and M.Version("capture", {}) == 2)
  local v2 = { version = 2, char = "A-R", world = { nodes = {} } }
  local v3 = M.Run("capture", v2)
  check("capture 2 -> 6: nothing changes but the version (no facts before)", v3 ~= v2 and v3.version == 6
    and v3.char == "A-R" and v3.facts == nil and #v3.world.nodes == 0 and v2.version == 2)
  local c3 = { version = 3, facts = { settings = { MOB_TIME = 30, SKILL_TIME = 40 } } }
  local c4 = M.Run("capture", c3)
  local k = c4.facts.settings
  check("capture 3 -> 6: the facts' settings completed, a value present kept", c4.version == 6
    and k.MOB_TIME == 30 and k.SKILL_TIME == 40 and k.ESCORT_SPEED == 2.5 and k.ESCORT_MARGIN == 90
    and k.ELITE_RANKS[1] and k.ELITE_RANKS[3] and not k.ELITE_RANKS[0] and c3.facts.settings.ESCORT_SPEED == nil)
  local c5 = M.Run("capture", { version = 4, facts = { steps = {} } })
  check("capture 4 -> 6: nothing changes but the version (no measure before)", c5.version == 6
    and c5.measure == nil and #c5.facts.steps == 0)
  local c6 = M.Run("capture", { version = 5, facts = { steps = {} }, custom = { steps = {} } })
  check("capture 5 -> 6: the former problem kept, nothing changes but the version", c6.version == 6
    and c6.custom ~= nil and #c6.facts.steps == 0)

  local cur = { dataVersion = 3, x = 1 }
  check("current: the same table, unchanged", M.Run("settings", cur) == cur and same(cur, { dataVersion = 3, x = 1 }))

  local d = { dataVersion = 1, old = "o", chars = { a = { 1 } } }
  local before = M.Copy(d)
  local out = M.Run("settings", d)
  check("from 1: a migrated copy", out ~= d and out.moved == "o" and out.old == nil and out.count == 1
    and out.dataVersion == 3 and same(out.chars, { a = { 1 } }) and out.chars ~= d.chars)
  check("from 1: input unchanged", same(d, before))
  out = M.Run("settings", { dataVersion = 2, old = "o" })
  check("from 2: the last step only", out.old == "o" and out.moved == nil and out.count == 1)
  out = M.Run("settings", { old = "o" })
  check("no version: from 1", out.moved == "o" and out.count == 1 and out.dataVersion == 3)

  local r1, r2, r3, r4 = M.Run("settings", { dataVersion = 4 })
  check("newer", r1 == nil and r2 == "newer" and r3 == 4 and r4 == 3)
  r1, r2, r3 = M.Run("settings", { dataVersion = "x" })
  check("invalid version: failed", r1 == nil and r2 == "failed" and type(r3) == "string")

  local t = { a = { b = { 1, 2 } }, [3] = "x" }
  local c = M.Copy(t)
  check("copy: equal, distinct tables", same(t, c) and c ~= t and c.a ~= t.a and c.a.b ~= t.a.b)
end

do
  local M = Engine("settings")
  local d = { dataVersion = 1, old = "o" }
  local before = M.Copy(d)
  local r1, r2, r3 = M.Run("settings", d)
  check("failing step: failed with set, version, error", r1 == nil and r2 == "failed"
    and r3:find("settings 2", 1, true) ~= nil and r3:find("boom", 1, true) ~= nil)
  check("failing step: input unchanged", same(d, before))
end

---------------------------------------------------------------------------
-- Login (US1)
---------------------------------------------------------------------------
-- The addon loaded with the test steps, then logged in.
local function login(saved, fail)
  return H.login(saved, { ["Migrations.lua"] = function(ns, env)
    TS(ns.Migrations, fail)
    env.date = function() return "2026-12-04 10:00:00" end
  end })
end
local function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = copy(v) end
  return out
end
-- Chat lines holding text.
local function lines(log, text)
  local out = {}
  for _, m in ipairs(log.chat) do
    if m:find(text, 1, true) then out[#out + 1] = m end
  end
  return out
end
-- The texts are found in this order in s.
local function inOrder(s, texts)
  local at = 1
  for _, text in ipairs(texts) do
    local i = s:find(text, at, true)
    if not i then return false end
    at = i + #text
  end
  return true
end
local function popupShown(log, name)
  for _, p in ipairs(log.popups) do
    if p == name then return true end
  end
  return false
end
local QUIET = #select(3, login({})).chat -- chat lines of a login with nothing to say

local function chars()
  return { ["Test-Realm"] = { custom = { list = { 1 } } }, ["Other-Realm"] = { mapWhole = false } }
end

do
  local env, _, log = login({ ForeverQuestPlannerSettings = { dataVersion = 1, old = "o", chars = chars() } })
  local s = env.ForeverQuestPlannerSettings
  check("one step behind and more: migrated", s.moved == "o" and s.old == nil and s.count == 1 and s.dataVersion == 3)
  check("every character's record kept", same(s.chars, chars()))
  check("migrated: nothing said", #log.chat == QUIET)
end

do
  local env = login({ ForeverQuestPlannerSettings = { dataVersion = 2, old = "o" } })
  local s = env.ForeverQuestPlannerSettings
  check("from 2: the last step only", s.old == "o" and s.moved == nil and s.count == 1 and s.dataVersion == 3)
end

do
  local given = { dataVersion = 3, chars = chars() }
  local env = login({ ForeverQuestPlannerSettings = given })
  check("current: the same table, unchanged", env.ForeverQuestPlannerSettings == given
    and same(given.chars, chars()) and given.count == nil)
end

do
  local env = login({ ForeverQuestPlannerSettings = { old = "o" } })
  local s = env.ForeverQuestPlannerSettings
  check("no version: taken as 1", s.moved == "o" and s.count == 1 and s.dataVersion == 3)
end

do
  local env = login({ ForeverQuestPlannerDB = { ["Test-Realm"] = { count = 2 } } })
  local db = env.ForeverQuestPlannerDB
  check("quest log images migrated", db.mark == true and db.dataVersion == 2 and db["Test-Realm"].count == 2)
end

do
  local env = login({ ForeverQuestPlannerSettings = { dataVersion = 1, old = "o" },
    ForeverQuestPlannerDB = { ["Test-Realm"] = {} } })
  check("both sets behind: both migrated", env.ForeverQuestPlannerSettings.dataVersion == 3
    and env.ForeverQuestPlannerDB.dataVersion == 2 and env.ForeverQuestPlannerDB.mark == true)
end

do
  local env, ns = login({})
  ns.Settings()
  check("first install: settings stamped", env.ForeverQuestPlannerSettings.dataVersion == 3)
  env.C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, GetInfo = function() end }
  ns.Snapshot()
  check("first capture of the quest log: stamped", env.ForeverQuestPlannerDB.dataVersion == 2
    and env.ForeverQuestPlannerDB["Test-Realm"] ~= nil)
end

do -- nothing reaches the addon before its saved data is ready
  local calls = 0
  local _, ns, log = H.session({}, { ["Migrations.lua"] = function(n) TS(n.Migrations) end })
  ns.Geo.ForgetTeleportDests = function() calls = calls + 1 end
  log.fire("SPELLS_CHANGED")
  check("before ADDON_LOADED: no event handled", calls == 0)
  log.fire("ADDON_LOADED", "ForeverQuestPlanner")
  log.fire("PLAYER_LOGIN")
  log.fire("SPELLS_CHANGED")
  check("after the login: events handled", calls == 1)
end

---------------------------------------------------------------------------
-- Failed migration (US2)
---------------------------------------------------------------------------
local function saved()
  return { ForeverQuestPlannerSettings = { dataVersion = 1, old = "o", chars = chars(),
      learned = { passes = {}, teleportArrivals = {}, chars = {} } },
    ForeverQuestPlannerDB = { ["Test-Realm"] = { count = 1 } }, ForeverQuestPlannerBench = { ["Test-Realm"] = {} } }
end

do
  local data = saved()
  local settings, db = data.ForeverQuestPlannerSettings, data.ForeverQuestPlannerDB
  local before, beforeDb = copy(settings), copy(db)
  local calls = 0
  local env, ns, log = login(data, "settings")
  check("failed: the saved data unchanged", env.ForeverQuestPlannerSettings == settings and same(settings, before)
    and env.ForeverQuestPlannerDB == db and same(db, beforeDb))
  local b = env.ForeverQuestPlannerBackup
  check("failed: a copy of the live data kept", type(b) == "table" and same(b.settings, before)
    and b.settings ~= settings and same(b.questLogs, beforeDb) and type(b.made) == "string" and b.erased == nil)
  check("failed: no capture in the copy", b.ForeverQuestPlannerBench == nil and b.capture == nil)
  local said = lines(log, "boom")
  check("failed: told once, with the error", #said == 1)
  check("failed: the ways out, in order", said[1] ~= nil and inOrder(said[1],
    { "version précédente", "version corrigée", "/fqp reset :", "/fqp reset all" }))
  local n = #log.chat
  env.SlashCmdList.FOREVERQUESTPLANNER("hearth")
  check("failed: other commands refused", #log.chat == n + 1 and log.chat[n + 1]:find("seuls", 1, true) ~= nil
    and settings.chars["Test-Realm"].noHearth == nil)
  ns.Geo.ForgetTeleportDests = function() calls = calls + 1 end
  log.fire("SPELLS_CHANGED")
  check("failed: no event handled", calls == 0)
end

do -- a failure again: the copy kept first stays
  local data = saved()
  data.ForeverQuestPlannerBackup = { settings = { marker = 1 } }
  local env = login(data, "settings")
  check("failed again: the first copy kept", same(env.ForeverQuestPlannerBackup, { settings = { marker = 1 } }))
end

for _, case in ipairs({ { "reset", "FQP_RESET" }, { "reset all", "FQP_RESET_ALL" } }) do
  local cmd, popup = case[1], case[2]
  local env, ns, log = login(saved(), "settings")
  env.SlashCmdList.FOREVERQUESTPLANNER(cmd)
  check(cmd .. " while disabled: asks", log.popups[#log.popups] == popup)
  env.StaticPopupDialogs[popup].OnAccept()
  local s, b = env.ForeverQuestPlannerSettings, env.ForeverQuestPlannerBackup
  check(cmd .. " while disabled: characters erased, reload", s.chars == nil and env.ForeverQuestPlannerDB == nil
    and env.ForeverQuestPlannerBench == nil and log.reloads == 1)
  if cmd == "reset" then
    check(cmd .. ": learned kept with its version", s.learned ~= nil and s.dataVersion == 1)
  else
    check(cmd .. ": learned erased, current version", s.learned == nil
      and s.dataVersion == ns.Migrations.Current("settings"))
  end
  check(cmd .. ": the copy kept, marked erased", type(b) == "table" and b.erased == true and b.settings.old == "o")
end

---------------------------------------------------------------------------
-- A fixed version, with a copy kept (US2)
---------------------------------------------------------------------------
local function backup(erased)
  return { settings = { dataVersion = 1, old = "b", chars = chars() }, made = "2026-12-01 10:00:00",
    erased = erased }
end

do
  local data = saved()
  data.ForeverQuestPlannerBackup = backup(nil)
  local env, _, log = login(data)
  check("fixed, not erased: migrated, copy deleted, nothing asked", env.ForeverQuestPlannerSettings.moved == "o"
    and env.ForeverQuestPlannerBackup == nil and not popupShown(log, "FQP_FORMER_DATA"))
end

local function erasedLogin(fail)
  return login({ ForeverQuestPlannerSettings = { dataVersion = 3, chars = { ["Test-Realm"] = { now = true } } },
    ForeverQuestPlannerDB = { dataVersion = 2, ["Test-Realm"] = { now = true } },
    ForeverQuestPlannerBackup = backup(true) }, fail)
end

do
  local env, _, log = erasedLogin()
  check("fixed, erased: asked", popupShown(log, "FQP_FORMER_DATA") and env.ForeverQuestPlannerBackup ~= nil)
  env.StaticPopupDialogs.FQP_FORMER_DATA.OnAccept()
  local s = env.ForeverQuestPlannerSettings
  check("former data got back: migrated in place of the current", s.moved == "b" and s.count == 1
    and s.dataVersion == 3 and same(s.chars, chars()) and env.ForeverQuestPlannerDB == nil)
  check("former data got back: copy deleted, reload", env.ForeverQuestPlannerBackup == nil and log.reloads == 1)
end

do
  local env, _, log = erasedLogin()
  env.StaticPopupDialogs.FQP_FORMER_DATA.OnCancel()
  check("current data kept: copy deleted, no reload", env.ForeverQuestPlannerSettings.chars["Test-Realm"].now
    and env.ForeverQuestPlannerDB["Test-Realm"].now and env.ForeverQuestPlannerBackup == nil and log.reloads == 0)
end

do
  local env = erasedLogin()
  local _, _, log = login({ ForeverQuestPlannerSettings = env.ForeverQuestPlannerSettings,
    ForeverQuestPlannerDB = env.ForeverQuestPlannerDB, ForeverQuestPlannerBackup = env.ForeverQuestPlannerBackup })
  check("no answer: asked again at the next login", popupShown(log, "FQP_FORMER_DATA"))
end

do -- US2-6: the copy still cannot be migrated
  local env, _, log = erasedLogin("settings")
  check("copy still failing: kept, told once, nothing asked", env.ForeverQuestPlannerBackup ~= nil
    and #lines(log, "boom") == 1 and not popupShown(log, "FQP_FORMER_DATA"))
  env.SlashCmdList.FOREVERQUESTPLANNER("hearth")
  check("copy still failing: the addon works", env.ForeverQuestPlannerSettings.chars["Test-Realm"].noHearth == true)
end

---------------------------------------------------------------------------
-- Data of a newer version (US3)
---------------------------------------------------------------------------
for _, case in ipairs({
  { "settings newer", { ForeverQuestPlannerSettings = { dataVersion = 4, chars = chars() } }, "4", "3" },
  { "quest log images newer", { ForeverQuestPlannerDB = { dataVersion = 3, ["Test-Realm"] = {} } }, "3", "2" },
}) do
  local name, data, v, c = case[1], case[2], case[3], case[4]
  local before = copy(data)
  local env, _, log = login(data)
  check(name .. ": untouched", env.ForeverQuestPlannerSettings == data.ForeverQuestPlannerSettings
    and env.ForeverQuestPlannerDB == data.ForeverQuestPlannerDB and same(data, before)
    and env.ForeverQuestPlannerBackup == nil)
  local said = lines(log, "plus récente")
  check(name .. ": told with both versions", #said == 1 and inOrder(said[1], { v, c }))
  local n = #log.chat
  env.SlashCmdList.FOREVERQUESTPLANNER("hearth")
  check(name .. ": commands refused", #log.chat == n + 1 and log.chat[n + 1]:find("plus récente", 1, true) ~= nil)
  local shown = #log.popups
  env.SlashCmdList.FOREVERQUESTPLANNER("reset")
  check(name .. ": no reset", #log.popups == shown)
end

do -- newer data and a failing step: the newer data is what is told, nothing copied
  local env, _, log = login({ ForeverQuestPlannerSettings = { dataVersion = 4 },
    ForeverQuestPlannerDB = { ["Test-Realm"] = {} } }, "questLogs")
  check("newer and failing: newer told, no copy", #lines(log, "plus récente") == 1 and #lines(log, "boom") == 0
    and env.ForeverQuestPlannerBackup == nil)
end

---------------------------------------------------------------------------
-- Test bench captures (US4)
---------------------------------------------------------------------------
do
  local env, ns = login({})
  local first, again = { char = "A-R", n = 1 }, { char = "A-R", n = 2 }
  ns.SaveCapture(first)
  check("capture: stamped", env.ForeverQuestPlannerBench["A-R"] == first
    and first.version == ns.Migrations.Current("capture"))
  ns.SaveCapture(again)
  check("capture: a new one replaces the character's", env.ForeverQuestPlannerBench["A-R"] == again)
  ns.SaveCapture({ char = "B-R" })
  check("capture: the other characters' kept", env.ForeverQuestPlannerBench["A-R"] == again
    and env.ForeverQuestPlannerBench["B-R"] ~= nil)
end

do
  local bench = { ["A-R"] = { version = 1, char = "A-R" }, ["B-R"] = { char = "B-R" } }
  local before = copy(bench)
  local env = login({ ForeverQuestPlannerBench = bench })
  check("captures not migrated at login", env.ForeverQuestPlannerBench == bench and same(bench, before))
end

finish()
