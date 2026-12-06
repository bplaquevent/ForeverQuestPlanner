-- Requirement coverage of a specification: every functional requirement (a bold **FR-xxx** of its
-- spec.md) has its check, a describe("FR-xxx …") in a spec file of a test directory. Loaded with dofile
-- by the coverage specs of tests/computation/ (spec 003) and tests/solver/ (spec 004).
local Coverage = {}

function Coverage.Read(path)
  local f = assert(io.open(path, "r"))
  local text = f:read("*a")
  f:close()
  return text
end

-- The spec files of dir, without its coverage spec.
function Coverage.SpecFiles(dir)
  local names = {}
  local ok, lfs = pcall(require, "lfs")
  if ok then
    for name in lfs.dir(dir) do names[#names + 1] = name end
  else
    local p = assert(io.popen("ls " .. dir))
    for name in p:lines() do names[#names + 1] = name end
    p:close()
  end
  local out = {}
  for _, name in ipairs(names) do
    if name:match("_spec%.lua$") and name ~= "coverage_spec.lua" then out[#out + 1] = dir .. "/" .. name end
  end
  return out
end

-- The requirements of specPath with no describe in the spec files of dir, sorted; nil, "no requirement"
-- when the spec states none.
function Coverage.Missing(specPath, dir)
  local ids = {}
  for id in Coverage.Read(specPath):gmatch("%*%*FR%-(%d%d%d)%*%*") do ids[#ids + 1] = "FR-" .. id end
  if #ids == 0 then return nil, "no requirement" end
  local described = {}
  for _, path in ipairs(Coverage.SpecFiles(dir)) do
    for id in Coverage.Read(path):gmatch('describe%("(FR%-%d%d%d)[ "]') do described[id] = true end
  end
  local missing = {}
  for _, id in ipairs(ids) do
    if not described[id] then missing[#missing + 1] = id end
  end
  table.sort(missing)
  return missing
end

return Coverage
