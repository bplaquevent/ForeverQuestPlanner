-- Forever Quest Planner: offline test bench (Lua 5.1, no game needed).
-- Loads a Roadbook problem captured in game by /fqp dump (then /reload) and runs the solver
-- (Solver.lua, the same file as in the game) on it.
--
-- Usage: lua5.1 tools/bench.lua <file> [--char NAME] [--save NAME] [--steps] [--evals N] [--custom N] [--service]
--        [--facts]
--   <file>       the SavedVariables file (WTF/Account/<ACCOUNT>/SavedVariables/ForeverQuestPlanner.lua)
--                or a saved case (tools/cases/<name>.lua)
--   --char NAME  character to use ("Name-Realm"; default: the most recent capture)
--   --save NAME  save the problem as a test case: tools/cases/<NAME>.lua
--   --evals N    evaluation budget of the optimizer
--   --custom N   Roadbook test: a list made of the first N candidate quests of a former capture (no
--                follow-up), planned by the solver (the capture's own list, if any, otherwise)
--   --service    service shortcut test: a service step at the place of the last quest step, that must
--                come first
--   --steps      print every step of the Roadbooks
--   --facts      print what the facts of the new solver hold (specs/004-solver-rewrite), then stop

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
    "N] [--service] [--facts]")
end
if opts.service and not opts.custom then fail("--service: with --custom") end

-- The addon's files in pure Lua, the same as in the game: the solver (Solver.lua), the new solver (the
-- Solver/ files of the .toc, run from the repository's root) and the saved data steps (Migrations.lua). An
-- addon file is called with the addon name and namespace.
local ns = {}
local function LoadAddonFile(name)
  local chunk, err = loadfile(root .. "/" .. name)
  if not chunk then fail(err) end
  chunk("ForeverQuestPlanner", ns)
end
LoadAddonFile("Solver.lua")
local addonFiles = dofile(root .. "/tests/harness.lua").files()
for _, f in ipairs(dofile(root .. "/tools/check_solver.lua").SolverFiles(addonFiles)) do LoadAddonFile(f) end
LoadAddonFile("Migrations.lua")
local S, Migrations = ns.Solver, ns.Migrations

-- Problem: a case file returns it; a SavedVariables file holds ForeverQuestPlannerBench[char].
local function LoadProblem(path)
  local f, e = loadfile(path)
  if not f then fail(e) end
  local env = {}
  setfenv(f, env)
  local ret = f()
  if type(ret) == "table" and ret.world then return ret end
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

local function ZoneName(P, p)
  if not p then return "?" end
  local z = S.ZoneId(S.World(P), p)
  return z and P.world.zones[z] and P.world.zones[z].name or p.zoneName or "?"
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

local pl, w = P.player, P.world
print(string.format("== %s, captured %s (format %s)", tostring(P.char), tostring(P.date), tostring(P.version)))
print(string.format("Character: %s %s level %d (%d / %d XP, %d rested), speed %.1f, in %s",
  tostring(pl.race), tostring(pl.class), pl.level, pl.xp or 0, pl.xpMax or 0, pl.rested or 0, pl.speed,
    ZoneName(P, pl.pos)))
local knownN = 0
for _, n in ipairs(w.nodes) do if n.known then knownN = knownN + 1 end end
print(string.format("World: %d flight nodes (%d known), %d flight lines, %d docks, %d lines, %d passes, %d innkeepers, "
  .. "%d zones, %d cells",
  #w.nodes, knownN, #w.edges, #w.docks, #w.links, #w.passes, #w.inns, Count(w.zones), P.cells or 0))
for _, s in ipairs(w.recall) do
  local dest = s.bind and ("bind: " .. tostring(w.bindName)) or ZoneName(P, s.p)
  print(string.format("  way back %s (%s): %s, ready in %s, cooldown %s%s", tostring(s.name), tostring(s.key), dest,
    Time(s.ready), Time(s.cd), s.charges and (", " .. s.charges .. " charges") or ""))
end
print(string.format("List: %d quests", P.custom and #(P.custom.tasks or P.custom.list or {}) or 0))

-- The facts of the new solver: their counts.
if opts.facts then
  local F = P.facts
  if not F then
    print("Facts: captured before facts")
    os.exit(0)
  end
  local points, spawns = 0, 0
  for _, st in ipairs(F.steps) do
    points = points + #(st.points or {})
    for _, m in ipairs(st.objective and st.objective.monsters or {}) do spawns = spawns + #(m.spawns or {}) end
  end
  print(string.format("Facts: %d quests, %d steps, %d points, %d spawns, %d rules, %d not planned", Count(F.quests),
    #F.steps, points, spawns, #(F.rules or {}), #(F.unplanned or {})))
  os.exit(0)
end

-- A Roadbook computed in game, evaluated again by the solver.
local function Report(name, b)
  print("")
  print("== Roadbook " .. name .. " (current planner)")
  if not b.route then
    print("  not computed: " .. tostring(b.err))
    return
  end
  local route = b.route
  local info = b.info or {}
  print(string.format("  %d steps, in game: %s, %d XP", #route - 1, Time(info.total), info.xp or 0))
  local full = S.Evaluate(P, route, {})
  print(string.format("  full evaluation: %s, %d XP (%d quests, %d monsters), level %d -> %d, %.0f XP/h",
    Time(full.time), full.xp, full.questXP, full.mobXP, pl.level, full.level, full.xp / math.max(full.time, 1) * 3600))
  if full.wait > 0 then print("  waiting for cooldowns: " .. Time(full.wait)) end
  for _, v in ipairs(full.violations) do
    print(string.format("  ! step %d (%s): %s", v.i - 1, tostring(route[v.i].title), v.what))
  end
  if opts.steps then
    print(string.format("  %4s %-7s %-44s %9s %9s %5s", "#", "kind", "step", "game", "full", "lvl"))
    for k = 2, #route do
      local st = route[k]
      local title = tostring(st.title or st.mode or "")
      if st.obj and st.obj.name then title = title .. " / " .. st.obj.name end
      print(string.format("  %4d %-7s %-44s %9s %9s %5d", k - 1, st.kind, title:sub(1, 44), Time(st.at),
        Time(full.at[k]), full.levels[k]))
    end
  end
end

if P.baseline and P.baseline.custom then Report("custom", P.baseline.custom) end

-- --service: is the service step the first one (a teleport may come before it)?
local function PrintServiceFirst(route)
  local k = 2
  while route[k] and route[k].kind == "hearth" do k = k + 1 end
  local first = route[k]
  print("  service first: " .. ((first and first.kind == "service") and "OK"
    or "WRONG (first step: " .. tostring(first and first.kind) .. ")"))
end

---------------------------------------------------------------------------
-- Optimizer, compared with the Roadbook of the current planner.
---------------------------------------------------------------------------
-- List made of the candidate quests of a former capture: their steps with a quest's order rules (pick-up first,
-- free objectives in any order, fixed ones at their place, turn-in last).
local function CustomFrom(n)
  local out, ci = { tasks = {}, steps = {}, pred = {} }, 0
  for _, t in ipairs(P.tasks or {}) do
    if #out.tasks >= n then break end
    if not t.dep then
      out.tasks[#out.tasks + 1] = { id = t.id, title = t.title }
      local ti = #out.tasks
      local list = {}
      for k, s in ipairs(t.stops) do
        local st = {}
        for key, v in pairs(s) do st[key] = v end
        ci = ci + 1
        st.ci, st.ti, st.tn, st.k = ci, ti, nil, nil
        out.steps[ci] = st
        list[k] = st
      end
      S.RankPreds(list, out.pred)
      for k, st in ipairs(list) do
        if st.glue and k > 1 then st.glueTo = list[k - 1].ci end
      end
    end
  end
  if opts.service then
    -- Service shortcut (Geo.ServiceStep): at the place of the last step (the player's place when the
    -- list is empty), before every other step.
    local at = ci > 0 and out.steps[ci].p or P.player.pos
    local svc = { kind = "service", p = at, work = P.k.SERVICE_TIME,
      title = "Service", ci = ci + 1 }
    out.steps[ci + 1] = svc
    for k = 1, ci do
      out.pred[k] = out.pred[k] or {}
      table.insert(out.pred[k], svc.ci)
    end
    out.first = svc.ci
  end
  return out
end
if opts.custom or (P.custom and P.custom.steps) then
  if opts.custom then P.custom = CustomFrom(tonumber(opts.custom)) end
  print("")
  print(string.format("== Custom Roadbook, %d quests, %d steps", #P.custom.tasks, #P.custom.steps))
  if P.baseline and P.baseline.custom and P.baseline.custom.route and not opts.custom then
    local r = S.Evaluate(P, P.baseline.custom.route, {})
    print(string.format("  current   total %s, %d XP", Time(r.time), r.xp))
  end
  S.clock = os.clock
  local co = S.Optimize(P, "custom", { maxEvals = opts.evals and tonumber(opts.evals) or nil })
  local levelWarn = 0
  for _, v in ipairs(co.res.violations) do if v.kind == "level" then levelWarn = levelWarn + 1 end end
  print(
    string.format("  optimized total %s, %d XP, %d quests below their level; %d evaluations, %d rebuilds kept, %.1f s",
    Time(co.res.time), co.res.xp, levelWarn, co.evals, co.rebuilt or 0, co.seconds or 0))
  if opts.steps then
    for k = 2, #co.route do
      local st = co.route[k]
      print(string.format("  %4d %-7s %-50s %9s  %s", k - 1, st.kind, tostring(st.title or ""):sub(1, 50),
        Time(co.res.at[k]),
        ZoneName(P, st.p)))
    end
  end
  if opts.service then PrintServiceFirst(co.route) end
end
if not (opts.custom or (P.custom and P.custom.steps)) then
  print("No list in this capture: use --custom N on a former one.")
end
