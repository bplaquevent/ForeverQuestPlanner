-- Every functional requirement of specs/003-roadbook-computation/spec.md has its check: a
-- describe("FR-0xx …") in a spec of tests/computation/.
local DIR = "tests/computation"

local function read(path)
  local f = assert(io.open(path, "r"))
  local text = f:read("*a")
  f:close()
  return text
end

local function specFiles()
  local names = {}
  local ok, lfs = pcall(require, "lfs")
  if ok then
    for name in lfs.dir(DIR) do names[#names + 1] = name end
  else
    local p = assert(io.popen("ls " .. DIR))
    for name in p:lines() do names[#names + 1] = name end
    p:close()
  end
  local out = {}
  for _, name in ipairs(names) do
    if name:match("_spec%.lua$") and name ~= "coverage_spec.lua" then out[#out + 1] = DIR .. "/" .. name end
  end
  return out
end

describe("Requirements of spec 003", function()
  it("each has its describe", function()
    local ids = {}
    for id in read("specs/003-roadbook-computation/spec.md"):gmatch("%*%*FR%-(%d%d%d)%*%*") do
      ids[#ids + 1] = "FR-" .. id
    end
    assert.is_true(#ids > 0)
    local described = {}
    for _, path in ipairs(specFiles()) do
      for id in read(path):gmatch('describe%("(FR%-%d%d%d)[ "]') do described[id] = true end
    end
    local missing = {}
    for _, id in ipairs(ids) do
      if not described[id] then missing[#missing + 1] = id end
    end
    assert.are.same({}, missing)
  end)
end)
