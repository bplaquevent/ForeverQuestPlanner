-- Forever Quest Planner: the saved data of the characters and what the addon learned in game, its
-- migration to the current structure when it is loaded (steps: Migrations.lua), and its erasing.

local _, ns = ...
local Migrations = ns.Migrations

local function CharKey()
  local name, realm = UnitFullName("player")
  realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
  return (name or "?") .. "-" .. (realm or "?")
end

-- What FQP saves: each character's data, ForeverQuestPlannerSettings.chars[CharKey()] (Settings()),
-- and apart from it, to be kept longer, what it learned in game (LearnedData()).

-- A zone pass as saved: its place and its two zones (a damaged entry would break every walk).
local function ValidPass(ps)
  return type(ps) == "table" and type(ps.a) == "number" and type(ps.b) == "number" and type(ps.c) == "number"
    and type(ps.x) == "number" and type(ps.y) == "number"
end

local function KeepValidPasses(list)
  local out = {}
  for _, ps in ipairs(type(list) == "table" and list or {}) do
    if ValidPass(ps) then out[#out + 1] = ps end
  end
  return out
end

-- The root of the saved settings, created when nothing was saved.
local function SettingsRoot()
  if type(ForeverQuestPlannerSettings) ~= "table" then
    ForeverQuestPlannerSettings = { dataVersion = Migrations.Current("settings") }
  end
  return ForeverQuestPlannerSettings
end

-- The root of the quest log images (one per character, QuestLog.lua), created when nothing was saved.
local function QuestLogsRoot()
  if type(ForeverQuestPlannerDB) ~= "table" then
    ForeverQuestPlannerDB = { dataVersion = Migrations.Current("questLogs") }
  end
  return ForeverQuestPlannerDB
end

local checkedLearned -- the learned data checked this session

-- Learned in game. True for every character: zone passes walked ({ c, x, y, a, b, n }), the places
-- really reached by the teleport spells (spell -> point). True for one character only:
-- chars[CharKey()], read through LearnedChar().
local function LearnedData()
  local root = SettingsRoot()
  root.learned = type(root.learned) == "table" and root.learned or {}
  local learned = root.learned
  if checkedLearned ~= learned then
    learned.passes = KeepValidPasses(learned.passes)
    learned.teleportArrivals = type(learned.teleportArrivals) == "table" and learned.teleportArrivals or {}
    learned.chars = type(learned.chars) == "table" and learned.chars or {}
    checkedLearned = learned
  end
  return learned
end

-- What was learned for the current character alone: { guid, mountSpeed, bind }. Saved under its name
-- with the game's identifier of the character: another character of the same name (one deleted, then
-- made again) starts afresh. Without the identifier, nothing is read nor kept.
local function LearnedChar()
  local guid = UnitGUID and UnitGUID("player")
  if not guid then return {} end
  local chars, key = LearnedData().chars, CharKey()
  local rec = chars[key]
  if type(rec) ~= "table" or rec.guid ~= guid then
    rec = { guid = guid }
    chars[key] = rec
  end
  return rec
end

local settingsCache = {}
local function Settings()
  local root = SettingsRoot()
  if settingsCache.root == root then return settingsCache.st end
  root.chars = root.chars or {}
  local key = CharKey()
  local st = root.chars[key]
  if not st then
    st = {}
    root.chars[key] = st
  end
  -- Cached once the character is fully known (name and realm).
  if not (key:find("^%?%-") or key:find("%-%?$")) then settingsCache.root, settingsCache.st = root, st end
  return st
end

-- Erases, for every character, their data and the captures (characters), what the addon learned in
-- game (learned), or both; what is not erased is kept as it is.
-- What is kept keeps its structure version (it may be a former one, while the addon is disabled by a failed
-- migration: the next login migrates it). A copy kept by a failed migration stays, marked as erased since.
local function EraseData(characters, learnedToo)
  local old = SettingsRoot()
  local root = {}
  if not characters then root.chars = old.chars end
  if not learnedToo then root.learned = old.learned end
  root.dataVersion = (root.chars or root.learned) and old.dataVersion or Migrations.Current("settings")
  ForeverQuestPlannerSettings = root -- a new table: what was cached from the former one is read again
  if characters then ForeverQuestPlannerDB, ForeverQuestPlannerBench = nil, nil end
  if type(ForeverQuestPlannerBackup) == "table" then ForeverQuestPlannerBackup.erased = true end
end

-- The live sets of saved data, migrated when they are loaded (the test bench captures are not: they are
-- migrated by the bench, in memory).
local LIVE = {
  { name = "settings", get = function() return ForeverQuestPlannerSettings end,
    set = function(v) ForeverQuestPlannerSettings = v end },
  { name = "questLogs", get = function() return ForeverQuestPlannerDB end,
    set = function(v) ForeverQuestPlannerDB = v end },
}

-- Every live set run through its steps (Migrations.Run): results[i] the migrated data of LIVE[i] (nil when
-- none was saved). Returns results, or nil, the state to report when one set cannot be migrated: data of a
-- newer version first (nothing of it can be read), otherwise the first failure.
local function MigrateSets(sets)
  local results, failure = {}, nil
  for i, set in ipairs(LIVE) do
    local data = sets[i]
    if data ~= nil then
      local out, why, a, b
      if type(data) == "table" then
        out, why, a, b = Migrations.Run(set.name, data)
      else
        why, a = "failed", set.name .. ": not a table"
      end
      if why == "newer" then return nil, { state = why, version = a, current = b } end
      if not out then failure = failure or { state = why, error = a } end
      results[i] = out
    end
  end
  if failure then return nil, failure end
  return results
end

-- The migrated sets become the saved data, stamped with their current version.
local function Commit(results)
  for i, set in ipairs(LIVE) do
    local out = results[i]
    if out then out[Migrations.sets[set.name].field] = Migrations.Current(set.name) end
    set.set(out)
  end
end

-- The kept copy (ForeverQuestPlannerBackup): the live data as it was before a failed migration, by set name
-- (specs/001-saved-data-migrations/data-model.md, Kept copy). former: its sets once migrated, waiting for
-- the player's answer.
local former

-- A copy of the live data is kept, unless one is already: the first one holds the oldest data.
local function KeepCopy(current)
  if type(ForeverQuestPlannerBackup) == "table" then return end
  local backup = { made = date("%Y-%m-%d %H:%M:%S") }
  for i, set in ipairs(LIVE) do backup[set.name] = Migrations.Copy(current[i]) end
  ForeverQuestPlannerBackup = backup
end

-- After a successful migration: a copy kept by a former failure is migrated too when the player erased
-- their data since (to ask whether to get it back), deleted otherwise.
local function CheckFormer()
  local backup = ForeverQuestPlannerBackup
  if type(backup) ~= "table" or not backup.erased then
    ForeverQuestPlannerBackup = nil
    return { state = "ok" }
  end
  local sets = {}
  for i, set in ipairs(LIVE) do sets[i] = backup[set.name] end
  local migrated, problem = MigrateSets(sets)
  if not migrated then return { state = "ok", formerError = problem.error or problem.state } end
  former = migrated
  return { state = "ok", askFormer = true }
end

-- When the saved variables are loaded, before anything reads them: every live set is migrated to its
-- current structure, and becomes the saved data only when all of them could be. Returns the state of the
-- saved data (specs/001-saved-data-migrations/contracts/saved-data.md).
local function PrepareSaved()
  local current = {}
  for i, set in ipairs(LIVE) do current[i] = set.get() end
  local results, problem = MigrateSets(current)
  if not results then
    if problem.state == "failed" then KeepCopy(current) end
    return problem
  end
  Commit(results)
  return CheckFormer()
end

-- A test bench capture (/fqp dump), stamped with its structure version, becomes the capture of its
-- character, in place of the former one (one per character).
local function SaveCapture(P)
  P.version = Migrations.Current("capture")
  if type(ForeverQuestPlannerBench) ~= "table" then ForeverQuestPlannerBench = {} end
  ForeverQuestPlannerBench[P.char] = P
end

-- The former data (the kept copy, migrated) replaces the current data, every set (one the copy has not is
-- removed); the copy is deleted. The caller reloads the interface.
local function RestoreFormer()
  Commit(former)
  former, ForeverQuestPlannerBackup = nil, nil
end

-- The kept copy is deleted, the current data stays.
local function DropFormer()
  former, ForeverQuestPlannerBackup = nil, nil
end

-- Shared with the next files.
ns.CharKey, ns.EraseData, ns.LearnedChar, ns.LearnedData = CharKey, EraseData, LearnedChar, LearnedData
ns.DropFormer, ns.PrepareSaved, ns.QuestLogsRoot = DropFormer, PrepareSaved, QuestLogsRoot
ns.RestoreFormer, ns.SaveCapture = RestoreFormer, SaveCapture
ns.Settings = Settings
