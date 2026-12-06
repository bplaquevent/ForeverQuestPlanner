-- The switch to the new solver (specs/004-solver-rewrite: US9, FR-027, FR-029).
local H = dofile("tests/harness.lua")
local Computation = dofile("tests/computation/support.lua")

-- The text of a file of the repository.
local function text(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

describe("FR-027 one solver", function()
  it("has no Solver.lua in the .toc", function()
    for line in text("ForeverQuestPlanner.toc"):gmatch("[^\r\n]+") do
      assert.are_not.equal("Solver.lua", line)
    end
  end)
  it("has no file of the .toc reading the former solver, nor the game part's former computations", function()
    for _, f in ipairs(H.files()) do
      local s = text(f)
      assert.is_nil(s:find("ns%.Solver[^%w_]"), f)
      for _, name in ipairs({ "MakeStops", "BestSpot", "ObjectiveXP", "SpotFactor", "GroupDungeons",
        "CustomConstraints", "UnitTime" }) do
        assert.is_nil(s:find("[%.%s]" .. name .. "[%s(=]"), f .. ": " .. name)
      end
    end
  end)
end)

describe("FR-029 saved Roadbooks of 0.1.1 kept", function()
  -- A Roadbook saved by 0.1.1: a pick-up below its level warned (levelWarn), no step key.
  local function saved()
    return { dataVersion = 1, chars = { ["A-R"] = { custom = { list = { { id = 7 } } }, roadbook = {
      steps = { { kind = "start", p = { c = 0, x = 0, y = 0 } },
        { kind = "take", at = 10, work = 10, p = { c = 0, x = 70, y = 0 },
          task = { id = 7, title = "Q", levelWarn = true, reqLevel = 32 } } },
      info = { count = 1, levels = { 30, 30 } } } } } }
  end
  it("migrates it: the same steps and list, no levelWarn", function()
    local ns = {}
    assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
    local before = saved()
    local out = ns.Migrations.Run("settings", saved())
    local ch = out.chars["A-R"]
    assert.are.same(before.chars["A-R"].custom, ch.custom)
    assert.are.equal(2, #ch.roadbook.steps)
    local take = ch.roadbook.steps[2]
    assert.are.same({ "take", 10, 32, "Q" }, { take.kind, take.at, take.task.reqLevel, take.task.title })
    assert.is_nil(take.task.levelWarn)
  end)
  it("keeps a step without a key: it matches no request until computed again", function()
    local _, gns = Computation.session()
    local ns = {}
    assert(loadfile("Migrations.lua"))("ForeverQuestPlanner", ns)
    local rec = ns.Migrations.Run("settings", saved()).chars["A-R"].roadbook.steps[2]
    local st = gns.Geo.DeserializeStep(rec, {})
    assert.are.same({ "take", 7, 70 }, { st.kind, st.task.id, st.p.x })
    assert.is_nil(gns.Geo.StepKey(st))
  end)
end)
