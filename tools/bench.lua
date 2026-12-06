-- Forever Quest Planner: offline test bench (Lua 5.1, no game needed).
-- Loads the facts of a Roadbook captured in game by /fqp dump (then /reload) and runs the solver (the Solver/
-- files of the .toc, the same as in the game) on them.
--
-- Usage: lua5.1 tools/bench.lua <file> [--char NAME] [--save NAME] [--steps] [--evals N] [--custom N] [--service]
--        [--facts] [--improve]
--   <file>       the SavedVariables file (WTF/Account/<ACCOUNT>/SavedVariables/ForeverQuestPlanner.lua)
--                or a saved case (tools/cases/<name>.lua)
--   --char NAME  character to use ("Name-Realm"; default: the most recent capture)
--   --save NAME  save the capture as a test case: tools/cases/<NAME>.lua
--   --evals N    evaluation budget of the solver (default 40000; 60 s of processor time at most)
--   --custom N   the list kept to its first N quests (Order.ListOrder)
--   --service    service shortcut test: a service step at the place of the last step, that must come first
--   --steps      print every step of the Roadbook
--   --facts      print what the facts hold and the speed measured in game, then stop
--   --improve    adaptive check (spec 005): the Roadbook's order kept as the saved one, the player moved to the
--                place of its last step, the time of the problem's preparation and of Plan.Improve (one check
--                of the game, with its limits), the time left of the saved order and of the best one found

local root = ((arg[0]:match("^(.*)/[^/]*$")) or ".") .. "/.."

local function fail(msg)
  io.stderr:write(msg .. "\n")
  os.exit(1)
end

-- Options.
local file, opts = nil, {}
local i = 1
while arg[i] do
  local a = arg[i]
  if a == "--char" or a == "--save" or a == "--evals" or a == "--custom" then
    local value = arg[i + 1]
    if not value or value:sub(1, 2) == "--" then fail(a .. ": a value is missing") end
    if (a == "--evals" or a == "--custom") and not tonumber(value) then fail(a .. ": a number is expected") end
    opts[a:sub(3)] = value
    i = i + 1
  elseif a == "--steps" then
    opts.steps = true
  elseif a == "--facts" then
    opts.facts = true
  elseif a == "--improve" then
    opts.improve = true
  elseif a == "--service" then
    opts.service = true
  elseif not file then
    file = a
  else
    fail("unexpected argument: " .. a)
  end
  i = i + 1
end
if not file then
  fail("usage: lua5.1 tools/bench.lua <file> [--char NAME] [--save NAME] [--steps] [--evals N] [--custom " ..
    "N] [--service] [--facts] [--improve]")
end

-- The addon's files in pure Lua, the same as in the game: the solver (the Solver/ files of the .toc, run from
-- the repository's root) and the saved data steps (Migrations.lua). An addon file is called with the addon name
-- and namespace.
local ns = {}
local function LoadAddonFile(name)
  local chunk, err = loadfile(root .. "/" .. name)
  if not chunk then fail(err) end
  chunk("ForeverQuestPlanner", ns)
end
local addonFiles = dofile(root .. "/tests/harness.lua").files()
for _, f in ipairs(dofile(root .. "/tools/check_solver.lua").SolverFiles(addonFiles)) do LoadAddonFile(f) end
LoadAddonFile("Migrations.lua")
local Migrations, RS = ns.Migrations, ns.RouteSolver

-- Problem: a case file returns it; a SavedVariables file holds ForeverQuestPlannerBench[char].
local function LoadProblem(path)
  local f, e = loadfile(path)
  if not f then fail(e) end
  local env = {}
  setfenv(f, env)
  local ret = f()
  if type(ret) == "table" and (ret.facts or ret.world) then return ret end
  local all = env.ForeverQuestPlannerBench
  if type(all) ~= "table" or not next(all) then
    fail("no capture in " .. path .. ": type /fqp dump in game, then /reload")
  end
  if opts.char then
    return all[opts.char] or fail("no capture for " .. opts.char)
  end
  local best
  for _, rec in pairs(all) do
    if not best or (rec.date or "") > (best.date or "") then best = rec end
  end
  return best
end

-- Writes a value as Lua source (sorted keys: stable files, readable diffs).
local function Serialize(v, indent, out)
  local t = type(v)
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 1e15 then out[#out + 1] = string.format("%d", v)
    else out[#out + 1] = string.format("%.10g", v) end
  elseif t == "string" then
    out[#out + 1] = string.format("%q", v)
  elseif t == "boolean" then
    out[#out + 1] = tostring(v)
  elseif t == "table" then
    local keys, n = {}, #v
    for k in pairs(v) do
      if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) and k ~= "W" and k ~= "prepared" then
        keys[#keys + 1] = k
      end
    end
    table.sort(keys, function(a, b)
      if type(a) == type(b) then return a < b end
      return type(a) == "number"
    end)
    local pad = indent .. "  "
    out[#out + 1] = "{\n"
    for k = 1, n do
      out[#out + 1] = pad
      Serialize(v[k], pad, out)
      out[#out + 1] = ",\n"
    end
    for _, k in ipairs(keys) do
      out[#out + 1] = pad
      if type(k) == "string" and k:match("^[%a_][%w_]*$") then out[#out + 1] = k
      else
        out[#out + 1] = "["
        Serialize(k, pad, out)
        out[#out + 1] = "]"
      end
      out[#out + 1] = " = "
      Serialize(v[k], pad, out)
      out[#out + 1] = ",\n"
    end
    out[#out + 1] = indent .. "}"
  else
    out[#out + 1] = "nil"
  end
end

local function Time(s)
  if not s then return "-" end
  s = math.floor(s + 0.5)
  local sign = s < 0 and "-" or ""
  s = math.abs(s)
  if s < 3600 then return string.format("%s%d min %02d", sign, math.floor(s / 60), s % 60) end
  return string.format("%s%d h %02d", sign, math.floor(s / 3600), math.floor((s % 3600) / 60))
end

local function Count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

local function ZoneName(W, zones, p)
  if not p then return "?" end
  local z = RS.World.ZoneId(W, p)
  return z and zones[z] and zones[z].name or p.zoneName or "?"
end

---------------------------------------------------------------------------
local P = LoadProblem(file)
-- The capture in the current structure, in memory only: the file read is never written.
do
  local out, why, a, b = Migrations.Run("capture", P)
  if why == "newer" then fail(string.format("capture format %d is newer than this bench's (%d)", a, b)) end
  if not out then fail(a) end
  P = out
end
if opts.save then
  -- A name only: it goes into a file path and a shell command.
  if not opts.save:match("^[%w_-]+$") then fail("--save: letters, digits, - and _ only") end
  os.execute("mkdir -p '" .. root .. "/tools/cases'")
  local path = root .. "/tools/cases/" .. opts.save .. ".lua"
  local out = { "-- Roadbook problem captured by /fqp dump (" .. tostring(P.char) .. ", " .. tostring(P.date) ..
    ").\nreturn " }
  Serialize(P, "", out)
  out[#out + 1] = "\n"
  local f = io.open(path, "w") or fail("cannot write " .. path)
  f:write(table.concat(out))
  f:close()
  print("Case saved: " .. path)
end

print(string.format("== %s, captured %s (format %s)", tostring(P.char), tostring(P.date), tostring(P.version)))
local F = P.facts
if not F then
  print("No facts in this capture (captured before the facts): capture it again with /fqp dump.")
  os.exit(0)
end
local pl, w = F.player, F.world
local W = RS.World.Build(w, F.settings)
print(string.format("Character: %s %s level %d (%d / %d XP, %d rested), speed %.1f, in %s",
  tostring(pl.race), tostring(pl.class), pl.level, pl.xp or 0, pl.xpMax or 0, pl.rested or 0, pl.speed,
    ZoneName(W, w.zones or {}, pl.pos)))
local knownN = 0
for _, n in ipairs(w.nodes) do if n.known then knownN = knownN + 1 end end
print(string.format("World: %d flight nodes (%d known), %d flight lines, %d docks, %d lines, %d passes, %d innkeepers, "
  .. "%d zones, %d cells",
  #w.nodes, knownN, #w.edges, #w.docks, #w.links, #w.passes, #w.inns, Count(w.zones), P.cells or 0))
for _, s in ipairs(w.recall) do
  local dest = s.bind and ("bind: " .. tostring(w.bindName)) or ZoneName(W, w.zones or {}, s.p)
  print(string.format("  way back %s (%s): %s, ready in %s, cooldown %s%s", tostring(s.name), tostring(s.key), dest,
    Time(s.ready), Time(s.cd), s.charges and (", " .. s.charges .. " charges") or ""))
end

-- --facts: what the facts hold and the speed measured in game.
if opts.facts then
  local points, spawns = 0, 0
  for _, st in ipairs(F.steps) do
    points = points + #(st.points or {})
    for _, m in ipairs(st.objective and st.objective.monsters or {}) do spawns = spawns + #(m.spawns or {}) end
  end
  print(string.format("Facts: %d quests, %d steps, %d points, %d spawns, %d rules, %d not planned", Count(F.quests),
    #F.steps, points, spawns, #(F.rules or {}), #(F.unplanned or {})))
  local m = P.measure
  if m then
    print(string.format("Measure in game: %d evaluations in %.1f s, %.0f per second", m.evals, m.seconds,
      m.evals / math.max(m.seconds, 1e-3)))
  else
    print("Measure in game: none")
  end
  os.exit(0)
end

-- --custom N: the facts kept to the first N quests of the list (their steps, the rules between them).
if opts.custom then
  local keep = {}
  for k, id in ipairs(RS.Order.ListOrder(F)) do
    if k <= tonumber(opts.custom) then keep[id] = true end
  end
  local quests, steps, index, rules = {}, {}, {}, {}
  for id, q in pairs(F.quests) do
    if keep[id] then quests[id] = q end
  end
  for k, st in ipairs(F.steps) do
    if not st.quest or keep[st.quest] then
      steps[#steps + 1] = st
      index[k] = #steps
    end
  end
  for _, r in ipairs(F.rules or {}) do
    if index[r[1]] and index[r[2]] then rules[#rules + 1] = { index[r[1]], index[r[2]] } end
  end
  F.quests, F.steps, F.rules = quests, steps, rules
end

-- --service: a service step (Geo.ServiceStep) at the place of the last step (the character's place without one),
-- before every other step.
if opts.service then
  local last = F.steps[#F.steps]
  table.insert(F.steps, 1, { kind = "service", points = { last and last.points[1] or pl.pos }, key = "service",
    title = "Service" })
  for _, r in ipairs(F.rules or {}) do r[1], r[2] = r[1] + 1, r[2] + 1 end
  F.rules = F.rules or {}
  for k = 2, #F.steps do F.rules[#F.rules + 1] = { 1, k } end
end

print(string.format("List: %d quests, %d steps", Count(F.quests), #F.steps))
local ctx = RS.Context.New({ clock = os.clock, pause = function() end, seed = 12345, maxTime = 60,
  maxEvals = opts.evals and tonumber(opts.evals) or 40000 })
local out = RS.Plan.Run(F, ctx)
local codes = {}
for _, l in ipairs(out.leftOut) do codes[#codes + 1] = tostring(l.id) .. " " .. l.code end
if opts.steps then
  print(string.format("  %4s %-8s %-8s %9s %9s %9s %5s  %s", "#", "kind", "quest", "travel", "on spot", "end", "lvl",
    "zone"))
  for k, e in ipairs(out.route) do
    print(string.format("  %4d %-8s %-8s %9s %9s %9s %5d  %s", k, e.step.kind, tostring(e.step.quest or ""),
      Time(e.travel), Time(e.onSpot), Time(e.endAt), e.level, ZoneName(W, w.zones or {}, e.point)))
  end
end
if opts.service then
  local k = 1
  while out.route[k] and out.route[k].step.kind == "hearth" do k = k + 1 end
  local first = out.route[k]
  print("  service first: " .. ((first and first.step.kind == "service") and "OK"
    or "WRONG (first step: " .. tostring(first and first.step.kind) .. ")"))
end
print(string.format("  route total %s, %d XP, level %d; left out: %s; %d evaluations (%s), %.1f s",
  Time(out.total), out.xp, out.levelAtEnd, #codes > 0 and table.concat(codes, ", ") or "none",
  out.stats.evaluations, out.stats.stoppedBy, out.stats.elapsed))
if opts.improve then
  local keys = {}
  for _, e in ipairs(out.route) do
    local k = e.step.kind
    if k ~= "travel" and k ~= "hearth" and k ~= "bind" and k ~= "fm" then keys[#keys + 1] = e.step.key end
  end
  local t0 = os.clock()
  local prob = RS.Plan.Prepare(F)
  local prepared = os.clock() - t0
  RS.Plan.Reposition(prob, out.route[#out.route].point)
  local check = RS.Context.New({ clock = os.clock, pause = function() end, seed = 12345, maxTime = 1,
    maxEvals = 400 })
  t0 = os.clock()
  local res, why = RS.Plan.Improve(prob, keys, check)
  local spent = os.clock() - t0
  if not res then
    print("  improve: " .. tostring(why))
  else
    print(string.format("  improve: prepared in %.3f s, check %.3f s (%d evaluations); saved order %s, best %s, "
      .. "gain %s", prepared, spent, res.evaluations, Time(res.saved), Time(res.best), Time(res.saved - res.best)))
  end
end
