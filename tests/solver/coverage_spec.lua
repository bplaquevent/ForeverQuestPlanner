-- Every functional requirement of specs/004-solver-rewrite/spec.md has its check: a
-- describe("FR-0xx …") in a spec of tests/solver/ (tests/coverage.lua).
local Coverage = dofile("tests/coverage.lua")

describe("FR coverage of spec 004", function()
  it("each requirement has its describe", function()
    assert.are.same({}, Coverage.Missing("specs/004-solver-rewrite/spec.md", "tests/solver"))
  end)
end)
