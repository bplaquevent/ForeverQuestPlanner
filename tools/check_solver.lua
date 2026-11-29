-- Checks of the new solver's conventions (the files of Solver/ listed in the .toc, ns.RouteSolver):
--   1. every function has its own describe("Module.Function") in tests/solver/*_spec.lua;
--   2. every validated rule of docs/solver/*.md ("- [x] **XP-01** …") is named by a test
--      (it("XP-01 …") or describe), and a test names validated rules only (no code before its rule is
--      validated); a rule is defined once;
--   3. every calculation can be replaced by a test (stubbed): no local function in a module, no
--      function of a module kept in a local variable (it is called through its module's table);
--   4. coverage: every line of every file runs in the tests (luacov's report). Lines only: a branch or
--      a function written on one line counts as run when the line is.
-- usage: lua5.1 tools/check_solver.lua static <rule documents and specs…>
--        lua5.1 tools/check_solver.lua coverage <luacov report>
-- Run by tools/check.sh and tests/run.sh. Its own tests: tests/tools/check_solver_spec.lua.

local C = {}

-- The solver's files, from the .toc (the only list of them).
function C.SolverFiles(files)
  local out = {}
  for _, f in ipairs(files) do
    if f:match("^Solver/") then out[#out + 1] = f end
  end
  return out
end

-- Every function of the solver, "Module.Function" ("RouteSolver.Function" outside any module), sorted.
function C.Functions(solver)
  local out = {}
  for name, v in pairs(solver or {}) do
    if type(v) == "function" then
      out[#out + 1] = "RouteSolver." .. name
    elseif type(v) == "table" then
      for fn, f in pairs(v) do
        if type(f) == "function" then out[#out + 1] = name .. "." .. fn end
      end
    end
  end
  table.sort(out)
  return out
end

-- The functions that no spec describes.
function C.Undescribed(functions, specs)
  local out = {}
  for _, name in ipairs(functions) do
    local found = false
    for _, text in pairs(specs) do
      if text:find('describe("' .. name .. '"', 1, true) then found = true end
    end
    if not found then out[#out + 1] = name end
  end
  return out
end

-- The rules a document defines: { { id, validated } }, in its order.
function C.Rules(text)
  local out = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    local mark, id = line:match("^%s*%- %[(.)%] %*%*(%u+%-%d%d)%*%*")
    if id then out[#out + 1] = { id = id, validated = mark == "x" or mark == "X" } end
  end
  return out
end

-- The rule identifiers named by the titles of a spec's describe and it blocks, as a set.
function C.Citations(text)
  local out = {}
  for _, word in ipairs({ "describe", "it" }) do
    for title in text:gmatch("%f[%w_]" .. word .. '%(%s*"([^"]*)"') do
      for id in title:gmatch("%f[%w]%u+%-%d%d%f[%D]") do out[id] = true end
    end
  end
  return out
end

-- What is wrong between the rules (documents: { [path] = text }) and the specs, sorted.
function C.RuleProblems(documents, specs)
  local out, rules, cited = {}, {}, {}
  for path, text in pairs(documents) do
    for _, r in ipairs(C.Rules(text)) do
      if rules[r.id] then out[#out + 1] = r.id .. ": defined twice (" .. path .. ")" end
      rules[r.id] = r
    end
  end
  for path, text in pairs(specs) do
    for id in pairs(C.Citations(text)) do
      cited[id] = true
      if not rules[id] then
        out[#out + 1] = id .. ": cited by " .. path .. " but defined by no document"
      elseif not rules[id].validated then
        out[#out + 1] = id .. ": cited by " .. path .. " but not validated"
      end
    end
  end
  for id, r in pairs(rules) do
    if r.validated and not cited[id] then out[#out + 1] = id .. ": validated, but no test cites it" end
  end
  table.sort(out)
  return out
end

-- A module's calculations a test could not replace: local functions, functions of a module kept in a
-- local variable. functions: C.Functions.
function C.LocalProblems(path, source, functions)
  local known, out = {}, {}
  for _, name in ipairs(functions) do known[name] = true end
  local code = source:gsub("%-%-%[%[.-%]%]", function(c) return (c:gsub("[^\n]", "")) end)
  local n = 0
  for line in (code .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    line = line:gsub("%-%-.*$", "")
    local where = path .. ":" .. n .. ": "
    if line:match("%f[%w_]local%s+function%f[^%w_]") or line:match("%f[%w_]local%s+[%w_%s,]-=%s*function%f[^%w_]") then
      out[#out + 1] = where .. "local function (make it a field of its module)"
    end
    local value = line:match("%f[%w_]local%s+[%w_%s,]-=(.*)$")
    for chain, after in (value or ""):gmatch("([%a_][%w_%.]*)%s*()") do
      local tail = chain:match("([%a_][%w_]*%.[%a_][%w_]*)$")
      if tail and known[tail] and value:sub(after, after) ~= "(" then
        out[#out + 1] = where .. tail .. " kept in a local variable (call it through its module)"
      end
    end
  end
  return out
end

-- What the coverage report lacks: each file there, without a line never run.
function C.CoverageProblems(report, files)
  local missed, out = {}, {}
  local summary = report:match("\nSummary\n(.*)$") or ""
  for file, count in summary:gmatch("(%S+)%s+%d+%s+(%d+)%s+[%d%.]+%%") do missed[file] = tonumber(count) end
  for _, f in ipairs(files) do
    if not missed[f] then
      out[#out + 1] = f .. ": run by no test"
    elseif missed[f] > 0 then
      out[#out + 1] = f .. ": " .. missed[f] .. " line(s) never run"
    end
  end
  return out
end

function C.Read(path)
  local f = assert(io.open(path, "r"))
  local text = f:read("*a")
  f:close()
  return text
end

-- The solver as the .toc loads it (ns.RouteSolver).
function C.Load(files)
  local ns = {}
  for _, f in ipairs(files) do assert(loadfile(f))("ForeverQuestPlanner", ns) end
  return ns.RouteSolver
end

-- The whole check (args: the command line's); prints what is wrong, returns the exit status.
function C.Main(args)
  local files = C.SolverFiles(dofile("tests/harness.lua").files())
  local problems = {}
  local function add(list)
    for _, p in ipairs(list) do problems[#problems + 1] = p end
  end
  if args[1] == "coverage" then
    add(C.CoverageProblems(C.Read(args[2]), files))
  elseif args[1] == "static" then
    local documents, specs = {}, {}
    for i = 2, #args do
      if args[i]:match("%.md$") then documents[args[i]] = C.Read(args[i])
      elseif args[i]:match("_spec%.lua$") then specs[args[i]] = C.Read(args[i]) end
    end
    local functions = C.Functions(C.Load(files))
    for _, name in ipairs(C.Undescribed(functions, specs)) do add({ name .. ": no describe(\"" .. name .. "\")" }) end
    add(C.RuleProblems(documents, specs))
    for _, f in ipairs(files) do add(C.LocalProblems(f, C.Read(f), functions)) end
  else
    problems = { "usage: check_solver.lua static <documents and specs…> | coverage <report>" }
  end
  for _, p in ipairs(problems) do print("solver: " .. p) end
  return #problems == 0 and 0 or 1
end

if arg and arg[0] and arg[0]:match("check_solver%.lua$") then os.exit(C.Main(arg)) end
return C
