-- Requirement coverage of spec 005 (adaptive following): every FR of the spec has its describe("FR-xxx …") in
-- tests/adaptive/ (tests/coverage.lua). Written last, so that every commit passes the checks.
local Coverage = dofile("tests/coverage.lua")

describe("FR coverage of spec 005", function()
  it("has a check for every requirement", function()
    assert.are.same({}, Coverage.Missing("specs/005-adaptive-following/spec.md", "tests/adaptive"))
  end)
end)
