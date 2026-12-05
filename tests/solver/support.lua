-- Shared by the specs of the new solver (specs/004-solver-rewrite): the solver loaded alone, a context and
-- facts made by hand with the addon's own settings. Loaded with dofile (its name does not end in _spec).
local Computation = dofile("tests/computation/support.lua")
local M = {}

-- The solver's files, from the .toc (tools/check_solver.lua), loaded into a fresh namespace.
function M.solver()
  local files = dofile("tools/check_solver.lua").SolverFiles(dofile("tests/harness.lua").files())
  local ns = {}
  for _, f in ipairs(files) do assert(loadfile(f))("ForeverQuestPlanner", ns) end
  return ns.RouteSolver
end

function M.pt(x, y, c) return { c = c or 1, x = x, y = y or 0 } end

-- A context with a clock standing still; extra replaces its options.
function M.ctx(RS, extra)
  local opts = { clock = function() return 0 end, pause = function() end, seed = 12345, maxTime = 30,
    maxEvals = 40000 }
  for k, v in pairs(extra or {}) do opts[k] = v end
  return RS.Context.New(opts)
end

-- The XP table of Data/GameData.lua.
local xpTable
local function XPTable()
  if not xpTable then
    local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
    assert(loadfile("Data/GameData.lua"))("ForeverQuestPlanner", ns)
    xpTable = ns.XP_TABLE
  end
  return xpTable
end

-- Facts of data-model.md: a level 30 character at (0, 0) walking 7 yards a second, the addon's settings,
-- one zone of levels 1-60, no quest and no step. Each table of extra is merged into the facts' one, any
-- other value replaces.
function M.facts(extra)
  local settings = {}
  for k, v in pairs(Computation.constants()) do settings[k] = v end
  local facts = {
    player = { level = 30, xp = 0, xpMax = 100000, rested = 0, maxLevel = 60, speed = 7, pos = M.pt(0) },
    xpTable = XPTable(),
    settings = settings,
    world = { zones = { [1] = { min = 1, max = 60 } } },
    quests = {},
    steps = {},
    rules = {},
  }
  for k, v in pairs(extra or {}) do
    if type(v) == "table" and type(facts[k]) == "table" then
      for kk, vv in pairs(v) do facts[k][kk] = vv end
    else
      facts[k] = v
    end
  end
  return facts
end

return M
