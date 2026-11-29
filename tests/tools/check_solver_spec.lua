-- The checks of the new solver's conventions (tools/check_solver.lua). The rules and tests written
-- here are made up: only tests/solver/ is checked.
local C = dofile("tools/check_solver.lua")

describe("check_solver.SolverFiles", function()
  it("keeps the files of Solver/, not the former Solver.lua", function()
    assert.are.same({ "Solver/XP.lua" }, C.SolverFiles({ "Solver.lua", "Solver/XP.lua", "UI/Tabs.lua" }))
  end)
end)

describe("check_solver.Functions", function()
  it("names every function by its module", function()
    local f = function() end
    assert.are.same({ "RouteSolver.Plan", "XP.Mob", "XP.Quest" },
      C.Functions({ XP = { Quest = f, Mob = f, TABLE = {} }, Plan = f, VERSION = 1 }))
  end)
  it("finds none without a solver", function()
    assert.are.same({}, C.Functions(nil))
  end)
end)

describe("check_solver.Undescribed", function()
  it("lists the functions without their describe", function()
    local specs = { a = 'describe("XP.Mob", function() end)\n-- describe(XP.Quest)' }
    assert.are.same({ "XP.Quest" }, C.Undescribed({ "XP.Mob", "XP.Quest" }, specs))
  end)
end)

describe("check_solver.Rules", function()
  it("reads the rules and whether they are validated", function()
    local text = "# T\n- [x] **XP-01** a\n- [ ] **XP-02** b\n- [!] **XP-03** c\ntext **XP-04** quoted"
    assert.are.same({ { id = "XP-01", validated = true }, { id = "XP-02", validated = false },
      { id = "XP-03", validated = false } }, C.Rules(text))
  end)
end)

describe("check_solver.Citations", function()
  it("reads the identifiers of the titles of describe and it", function()
    local text = 'describe("XP-01 and XP-02", function()\n it("XP-03 does", f) split("XP-04") -- XP-05\n end)'
    assert.are.same({ ["XP-01"] = true, ["XP-02"] = true, ["XP-03"] = true }, C.Citations(text))
  end)
end)

describe("check_solver.RuleProblems", function()
  local doc = "- [x] **XP-01** a\n- [ ] **XP-02** b"
  it("accepts a validated rule that is tested and a proposed one that is not", function()
    assert.are.same({}, C.RuleProblems({ d = doc }, { s = 'it("XP-01 a", f)' }))
  end)
  it("refuses a validated rule without test", function()
    assert.are.same({ "XP-01: validated, but no test cites it" }, C.RuleProblems({ d = doc }, {}))
  end)
  it("refuses a test of a rule not validated or unknown", function()
    assert.are.same({ "XP-02: cited by s but not validated", "XP-09: cited by s but defined by no document" },
      C.RuleProblems({ d = doc }, { s = 'it("XP-01 XP-02 XP-09", f)' }))
  end)
  it("refuses a rule defined twice", function()
    assert.are.same({ "XP-01: defined twice (d)" },
      C.RuleProblems({ d = "- [x] **XP-01** a\n- [x] **XP-01** b" }, { s = 'it("XP-01", f)' }))
  end)
end)

describe("check_solver.LocalProblems", function()
  local functions = { "XP.Mob" }
  local function problems(source) return C.LocalProblems("m.lua", source, functions) end
  it("refuses a local function, under both forms", function()
    assert.are.equal(1, #problems("local function a() end"))
    assert.are.equal(1, #problems("  local a = function(x) return x end"))
  end)
  it("refuses a function of a module kept in a local variable", function()
    assert.are.same({ "m.lua:1: XP.Mob kept in a local variable (call it through its module)" },
      problems("local f, g = ns.RouteSolver.XP.Mob, 1"))
  end)
  it("accepts a module kept in a local, a call, fields and comments", function()
    assert.are.same({}, problems("local XP = ns.RouteSolver.XP\nlocal x = XP.Mob(1)\nfunction XP.Mob(a) return a end\n"
      .. "-- local function no\n--[[\nlocal function no\n]]\nlocal w = k.WIDTH"))
  end)
  it("gives the line, after a block comment too", function()
    assert.are.equal("m.lua:4: local function (make it a field of its module)",
      problems("--[[\na\n]]\nlocal function b() end")[1])
  end)
end)

describe("check_solver.CoverageProblems", function()
  local report = "=====\nSummary\n=====\n\nFile         Hits Missed Coverage\n---\nSolver/A.lua 5    0      100.00%\n"
    .. "Solver/B.lua 5    1      83.33%\n---\nTotal        10   1      90.91%\n"
  report = report:gsub("=====\nSummary\n=====\n", "=====\nSummary\n")
  it("asks for every file, every line run", function()
    assert.are.same({ "Solver/B.lua: 1 line(s) never run", "Solver/C.lua: run by no test" },
      C.CoverageProblems("\n" .. report, { "Solver/A.lua", "Solver/B.lua", "Solver/C.lua" }))
  end)
end)

describe("check_solver.Read", function()
  it("reads a whole file", function()
    assert.is_truthy(C.Read("tools/check_solver.lua"):find("function C.Read", 1, true))
  end)
end)

describe("check_solver.Load", function()
  it("loads the files into one namespace", function()
    local seen = {}
    stub(_G, "loadfile").invokes(function(path)
      return function(_, ns)
        seen[#seen + 1] = path
        ns.RouteSolver = ns.RouteSolver or {}
        ns.RouteSolver[path] = true
      end
    end)
    local solver = C.Load({ "a", "b" })
    _G.loadfile:revert()
    assert.are.same({ "a", "b" }, seen)
    assert.are.same({ a = true, b = true }, solver)
  end)
end)

describe("check_solver.Main", function()
  local printed
  before_each(function()
    printed = {}
    stub(_G, "print").invokes(function(line) printed[#printed + 1] = line end)
  end)
  after_each(function() _G.print:revert() end)
  -- (each stub is reverted by the test itself: busted does not say it does it)
  local function with(files, solver, texts, run)
    stub(C, "SolverFiles").returns(files)
    stub(C, "Load").returns(solver)
    stub(C, "Read").invokes(function(path) return texts[path] end)
    local status = run()
    C.SolverFiles:revert()
    C.Load:revert()
    C.Read:revert()
    return status
  end

  it("succeeds when everything is in order", function()
    local status = with({ "Solver/XP.lua" }, { XP = { Mob = function() end } },
      { ["Solver/XP.lua"] = "function XP.Mob() end", ["r.md"] = "- [x] **XP-01** a",
        ["a_spec.lua"] = 'describe("XP.Mob", function() it("XP-01", f) end)' },
      function() return C.Main({ "static", "r.md", "a_spec.lua", "ignored.txt" }) end)
    assert.are.equal(0, status)
    assert.are.same({}, printed)
  end)
  it("tells each problem and fails", function()
    local status = with({ "Solver/XP.lua" }, { XP = { Mob = function() end } },
      { ["Solver/XP.lua"] = "local function a() end" },
      function() return C.Main({ "static" }) end)
    assert.are.equal(1, status)
    assert.are.same({ 'solver: XP.Mob: no describe("XP.Mob")',
      "solver: Solver/XP.lua:1: local function (make it a field of its module)" }, printed)
  end)
  it("checks the coverage report", function()
    local status = with({ "Solver/XP.lua" }, {}, { report = "\nSummary\n" },
      function() return C.Main({ "coverage", "report" }) end)
    assert.are.equal(1, status)
    assert.are.same({ "solver: Solver/XP.lua: run by no test" }, printed)
  end)
  it("tells its usage", function()
    assert.are.equal(1, C.Main({}))
    assert.is_truthy(printed[1]:find("usage", 1, true))
  end)
end)
