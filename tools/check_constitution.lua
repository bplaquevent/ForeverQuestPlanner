-- Integrity of the project's rules: the constitution (.specify/memory/constitution.md) and CLAUDE.md,
-- which imports it, refer only to files version-controlled in this repository, so that every working
-- copy holds the complete rules. Checked: Markdown links "[text](target)" and imports "@path" (outside
-- code); each must be a relative path, inside the repository, to a file or folder Git tracks. A web
-- link (http/https) names an external source and is allowed; a link to an anchor of the same page too.
-- usage: lua5.1 tools/check_constitution.lua   (from the repository root; run by tools/check.sh)
-- Its own tests: tests/tools/check_constitution_spec.lua.

local C = {}

C.FILES = { ".specify/memory/constitution.md", "CLAUDE.md" }

-- The text without its code: fenced blocks and inline code spans become blank (lines are kept).
function C.WithoutCode(text)
  local out, fenced = {}, false
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    if line:match("^%s*```") then
      fenced = not fenced
      line = ""
    elseif fenced then
      line = ""
    else
      line = line:gsub("`[^`]*`", "")
    end
    out[#out + 1] = line
  end
  return table.concat(out, "\n")
end

-- Every reference of a text, in order: { kind = "link" | "import", target = "…" }.
function C.References(text)
  local out = {}
  for line in (C.WithoutCode(text) .. "\n"):gmatch("([^\n]*)\n") do
    for target in line:gmatch("%]%(([^%)%s]+)[^%)]*%)") do out[#out + 1] = { kind = "link", target = target } end
    for target in (" " .. line):gmatch("%s@([^%s]+)") do out[#out + 1] = { kind = "import", target = target } end
  end
  return out
end

-- The repository path a reference of the file at "from" leads to, or nil and why not.
function C.Resolve(from, target)
  if target:match("^https?://") or target:match("^#") then return nil, "external" end
  if target:match("^/") or target:match("^~") or target:match("^%a[%w+.-]*:") then
    return nil, "not a relative path"
  end
  local parts = {}
  for part in from:gmatch("[^/]+") do parts[#parts + 1] = part end
  parts[#parts] = nil -- the folder of the file
  for part in target:gsub("#.*$", ""):gmatch("[^/]+") do
    if part == ".." then
      if #parts == 0 then return nil, "outside the repository" end
      parts[#parts] = nil
    elseif part ~= "." then
      parts[#parts + 1] = part
    end
  end
  return table.concat(parts, "/")
end

-- The files and folders Git tracks, from the output of "git ls-files".
function C.Tracked(listing)
  local tracked = {}
  for file in listing:gmatch("[^\n]+") do
    tracked[file] = true
    local folder = file:match("^(.*)/[^/]+$")
    while folder do
      tracked[folder] = true
      folder = folder:match("^(.*)/[^/]+$")
    end
  end
  return tracked
end

-- What is wrong with the references of the file "path" (its text given), as messages.
function C.Problems(path, text, tracked)
  local out = {}
  for _, ref in ipairs(C.References(text)) do
    local resolved, why = C.Resolve(path, ref.target)
    if not resolved and why ~= "external" then
      out[#out + 1] = path .. ": " .. ref.kind .. " " .. ref.target .. ": " .. why
    elseif resolved and not tracked[resolved] then
      out[#out + 1] = path .. ": " .. ref.kind .. " " .. ref.target .. ": not a file tracked by Git"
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

-- The whole check; prints what is wrong, returns the exit status. The sources may belong to another
-- user (read-only mount of tools/test.sh): Git is told the folder is safe for this one command.
function C.Main()
  local git = assert(io.popen("git -c safe.directory='*' ls-files"))
  local tracked = C.Tracked(git:read("*a"))
  git:close()
  local problems = {}
  for _, path in ipairs(C.FILES) do
    if not tracked[path] then problems[#problems + 1] = path .. ": not a file tracked by Git" end
    for _, p in ipairs(C.Problems(path, C.Read(path), tracked)) do problems[#problems + 1] = p end
  end
  for _, p in ipairs(problems) do print("constitution: " .. p) end
  return #problems == 0 and 0 or 1
end

if arg and arg[0] and arg[0]:match("check_constitution%.lua$") then os.exit(C.Main()) end
return C
