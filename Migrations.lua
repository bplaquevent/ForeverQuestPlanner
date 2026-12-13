-- Forever Quest Planner: the structure versions of the saved data and the steps that convert it, in pure
-- Lua (no game API): loaded by the game (SavedData.lua runs it at load) and by the test bench
-- (tools/bench.lua, for its captures).
-- Each set of saved data records the version of its structure in a field of its root. A change of the
-- structure appends one step to its set: steps[i] changes, in place, data of version first + i - 1 into
-- version first + i, and never writes the version field (Run does). Each step has its test in
-- tests/test_migrations.lua.

local _, ns = ...

local M = {}

M.sets = {
  -- the player's data: ForeverQuestPlannerSettings
  settings = { field = "dataVersion", first = 1, steps = {
    -- 1 -> 2: the tasks of each character's saved Roadbook lose `levelWarn` (a quest below its required level
    -- is no longer planned, specs/004-solver-rewrite FR-029, research R8). Its steps gain `key` and `atPickUp`
    -- from then on; a step saved before keeps none (no game data here to rebuild it).
    function(d)
      for _, char in pairs(type(d.chars) == "table" and d.chars or {}) do
        local rb = type(char) == "table" and char.roadbook
        for _, st in ipairs(type(rb) == "table" and type(rb.steps) == "table" and rb.steps or {}) do
          if type(st) == "table" and type(st.task) == "table" then st.task.levelWarn = nil end
        end
      end
    end,
    -- 2 -> 3: the session trace (Trace.lua) keeps its entries in `trace = { current, previous }`; a former trace
    -- (`roadbookTrace`, text lines) becomes the previous one, kept (specs/008-session-trace FR-011).
    function(d)
      for _, char in pairs(type(d.chars) == "table" and d.chars or {}) do
        if type(char) == "table" and type(char.roadbookTrace) == "table" then
          char.trace = { current = {}, previous = char.roadbookTrace }
          char.roadbookTrace = nil
        end
      end
    end,
  } },
  -- the quest log images: ForeverQuestPlannerDB
  questLogs = { field = "dataVersion", first = 1, steps = {} },
  -- one test bench capture: ForeverQuestPlannerBench[char] (numbered from 2, its former format number)
  capture = { field = "version", first = 2, steps = {
    -- 2 -> 3: the facts of the new solver (specs/004-solver-rewrite) beside the problem; a capture of
    -- version 2 has none, so nothing changes.
    function() end,
    -- 3 -> 4: the facts' settings gain the profession time, the escort's speed and margin and the elite
    -- ranks, with the values the addon had then.
    function(capture)
      local k = capture.facts and capture.facts.settings
      if not k then return end
      local added = { SKILL_TIME = 20, ESCORT_SPEED = 2.5, ESCORT_MARGIN = 90,
        ELITE_RANKS = { [1] = true, [2] = true, [3] = true } }
      for name, v in pairs(added) do
        if k[name] == nil then k[name] = v end
      end
    end,
    -- 4 -> 5: the speed of the new solver measured in game (`measure`, specs/004-solver-rewrite research
    -- R11); a capture of version 4 has none, so nothing changes.
    function() end,
    -- 5 -> 6: the facts alone are captured (no former problem: player, world, list, baselines at the root);
    -- a capture of version 5 keeps them, read by nothing, so nothing changes.
    function() end,
  } },
}

-- The current version of a set: its first one, raised by each of its steps.
function M.Current(name)
  local set = M.sets[name]
  return set.first + #set.steps
end

-- The version of a set's data: absent or below the first version (saved before the versions were
-- recorded) -> the first one; nil when it is not a positive integer.
function M.Version(name, data)
  local set = M.sets[name]
  local v = data[set.field]
  if v == nil then return set.first end
  if type(v) ~= "number" or v < 1 or v ~= math.floor(v) then return nil end
  return math.max(v, set.first)
end

-- A deep copy of saved data (no cycles: data read from a saved file).
function M.Copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[M.Copy(k)] = M.Copy(v) end
  return out
end

-- The set's data in the current version: the data itself when it is current, otherwise a migrated copy
-- (the data given is never changed); nil, "newer", version, current when it is beyond the current one;
-- nil, "failed", message when its version is invalid or a step raises.
function M.Run(name, data)
  local set = M.sets[name]
  local v, current = M.Version(name, data), M.Current(name)
  if not v then return nil, "failed", name .. ": invalid version " .. tostring(data[set.field]) end
  if v > current then return nil, "newer", v, current end
  if v == current then return data end
  local copy = M.Copy(data)
  local handler = debug and debug.traceback or tostring
  for from = v, current - 1 do
    local step = set.steps[from - set.first + 1]
    local ok, err = xpcall(function() step(copy) end, handler)
    if not ok then return nil, "failed", string.format("%s %d -> %d: %s", name, from, from + 1, tostring(err)) end
  end
  copy[set.field] = current
  return copy
end

-- Shared with the next files.
ns.Migrations = M
