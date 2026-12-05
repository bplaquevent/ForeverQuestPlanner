-- Every functional requirement of specs/003-roadbook-computation/spec.md has its check: a
-- describe("FR-0xx …") in a spec of tests/computation/ (tests/coverage.lua).
local Coverage = dofile("tests/coverage.lua")

describe("Requirements of spec 003", function()
  it("each has its describe", function()
    assert.are.same({}, Coverage.Missing("specs/003-roadbook-computation/spec.md", "tests/computation"))
  end)
end)
