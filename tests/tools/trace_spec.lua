-- The session trace's report (tools/trace.lua, specs/008-session-trace User Story 4), on the made-up saved
-- data tests/tools/trace_sample.lua.
local T = dofile("tools/trace.lua")
local SAMPLE = "tests/tools/trace_sample.lua"

local function Report(char)
  local data = assert(T.Load(SAMPLE))
  return T.Report(data, char)
end

describe("tools/trace.lua report", function()
  local text, replaced = Report("Zorbak-Fakerealm")

  it("replaces the character's and realm's names", function()
    assert.is_string(text)
    assert.is_nil(text:find("Zorbak", 1, true))
    assert.is_nil(text:find("Fakerealm", 1, true))
    assert.truthy(text:find("Testchar-Testrealm", 1, true))
    assert.is_true(replaced >= 3) -- the title, and the names in a Roadbook text
    assert.truthy(text:find("Names replaced: " .. replaced, 1, true))
  end)

  it("has a header: sessions, legacy lines, entries per kind, stats", function()
    assert.truthy(text:find("Sessions: 2", 1, true))
    assert.truthy(text:find("Legacy lines: 2", 1, true))
    assert.truthy(text:find("pos: 11", 1, true))
    assert.truthy(text:find("ms=0.0123", 1, true))
  end)

  it("lists the far step with both times, and the step never ended", function()
    assert.truthy(text:find("| kill:1 | kill | 140 | 370 |", 1, true))
    assert.is_nil(text:find("| take:1 | take |", 1, true)) -- on time
    assert.truthy(text:find("| turnin:1 | turnin | 100 | not done |", 1, true))
  end)

  it("gives the time on the spot of each step ended", function()
    assert.truthy(text:find("| kill:1 | 330 |", 1, true)) -- from 70.0 (within 50 yd of the last position) to 400
    assert.truthy(text:find("| take:1 | 10 |", 1, true))
  end)

  it("lists the detour", function()
    assert.truthy(text:find("| kill:1 | 1890 | 114 |", 1, true))
  end)

  it("lists the jump, not a move around a flight's end", function()
    assert.truthy(text:find("| +01:10.0 | +01:15.0 | 650 |", 1, true))
    assert.is_nil(text:find("| +01:15.0 | +01:20.0 |", 1, true))
  end)

  it("lists the recomputes and the adaptive pair", function()
    assert.truthy(text:find("replan: Recompute requested.", 1, true))
    assert.truthy(text:find("Adaptive checks less than 30 s apart: 1", 1, true))
  end)

  it("lists the death with its step", function()
    assert.truthy(text:find("| +01:40.0 | kill:1 | 270, 0 |", 1, true))
  end)

  it("splits the XP: kills, quests, the rest", function()
    assert.truthy(text:find("| Kills | 250 |", 1, true))
    assert.truthy(text:find("| Quests | 450 |", 1, true))
    assert.truthy(text:find("| Other | 0 |", 1, true))
  end)

  it("lists the gap", function()
    assert.truthy(text:find("| +01:40.0 | +03:20.0 | 100 |", 1, true))
  end)

  it("writes the timeline in order, the reload marked, unknown kinds kept", function()
    local a = text:find("legacy 01/12 10:00:00 focus take 5", 1, true)
    local b = text:find("rb k=focus step=take:1", 1, true)
    local c = text:find("reload n=31", 1, true)
    local d = text:find("newkind foo=bar", 1, true)
    assert.truthy(a and b and c and d)
    assert.is_true(a < b and b < c and c < d)
  end)
end)

describe("tools/trace.lua other cases", function()
  it("times the steps without a key by their index, a leg from its first travel step", function()
    local text = Report("Walker-Fakerealm")
    assert.truthy(text:find("| bind #3 | bind | 100 | 258 |", 1, true)) -- from the walk's focus at 2.0 to 260.0
    assert.truthy(text:find("| fm #5 | fm | 20 | replaced |", 1, true))
    assert.falsy(text:find("| travel #", 1, true))
    assert.falsy(text:find("| take:2 |", 1, true))
    assert.falsy(text:find("| fm #1 |", 1, true))
  end)

  it("lists no gap while resting since the start, one out of rest", function()
    local text = Report("Walker-Fakerealm")
    assert.falsy(text:find("| 1 | +00:02.0 |", 1, true))
    assert.truthy(text:find("| 2 | +00:00.0 | +01:40.0 | 100 |", 1, true))
  end)

  it("files the XP of a fight as kills, even with no dead target", function()
    local text = Report("Delver-Fakerealm")
    assert.truthy(text:find("| Kills | 150 |", 1, true)) -- in the fight, and 2 s after its end
    assert.truthy(text:find("| Other | 7 |", 1, true))
  end)

  it("lists no gap in an instance, shows a death there as in instance", function()
    local text = Report("Delver-Fakerealm")
    assert.falsy(text:find("| 1 | +00:45.0 | +02:45.0 |", 1, true))
    assert.truthy(text:find("| 1 | +02:55.0 | +04:35.0 | 100 |", 1, true))
    assert.truthy(text:find("| 1 | +02:45.0 | fm #1 Activer le vol de X | in instance |", 1, true))
  end)

  it("times a step focused again after another one from its new focus and its new plan", function()
    local text = Report("Loader-Fakerealm")
    assert.truthy(text:find("| kill:7 | kill | 170 | 560 |", 1, true)) -- from 40.0, planned 200 - 30
  end)

  it("lists no jump in the seconds after a load, one later", function()
    local text = Report("Loader-Fakerealm")
    assert.falsy(text:find("| 1 | +03:25.0 | +03:28.0 |", 1, true))
    assert.truthy(text:find("| 1 | +03:40.0 | +03:45.0 | 700 |", 1, true))
  end)

  it("names a step without a key by its plan entry's text", function()
    local text = Report("Delver-Fakerealm")
    assert.truthy(text:find("| fm #1 Activer le vol de X | fm | 20 | replaced |", 1, true))
  end)

  it("reads a former trace not migrated yet as legacy lines", function()
    local text = Report("Other-Fakerealm")
    assert.truthy(text:find("legacy 01/12 10:00:00 focus x", 1, true))
    assert.is_nil(text:find("Fakerealm", 1, true))
  end)

  it("refuses a character without a trace, or unknown", function()
    local data = assert(T.Load(SAMPLE))
    local text, err = T.Report(data, "Empty-Fakerealm")
    assert.is_nil(text)
    assert.is_string(err)
    assert.is_nil(T.Report(data, "Nobody-Nowhere"))
    assert.are.equal(1, T.Main({ SAMPLE, "--char", "Nobody-Nowhere" }))
  end)

  it("loads the file with no global reachable", function()
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write("os.exit(3)\n")
    f:close()
    local data, err = T.Load(path)
    os.remove(path)
    assert.is_nil(data)
    assert.is_string(err)
  end)

  it("reports a full current and previous trace in under 10 s", function()
    local cur, prev = { "0.0\tsession\tdate=2026-12-09 10:00:00" }, { "0.0\tsession\tdate=2026-12-09 09:00:00" }
    for i = 1, 4999 do
      local x = (i % 50) * 30
      cur[#cur + 1] = string.format("%d.0\tpos\tm=1\tc=1\tx=%d\ty=0\twhy=move", i * 5, x)
      prev[#prev + 1] = string.format("%d.0\trb\tk=focus\tstep=s%d\ttext=t", i, i % 30)
    end
    local data = { ForeverQuestPlannerSettings = { chars = { ["A-B"] = { trace = { current = cur,
      previous = prev } } } } }
    local t0 = os.clock()
    local text = T.Report(data, "A-B")
    assert.is_string(text)
    assert.is_true(os.clock() - t0 < 10)
  end)
end)
