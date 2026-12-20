-- Session trace report (specs/008-session-trace, User Story 4): reads the saved data of the game, takes a
-- character's previous and current traces, and writes a Markdown report: header, summaries, timeline, with
-- the character's and realm's names replaced. It prepares an analysis, it does not make one (see the skill
-- .claude/skills/fqp-trace). Entry format and summaries: specs/008-session-trace/contracts/trace-format.md.
-- Usage: lua5.1 tools/trace.lua <SavedVariables file> --char <Name-Realm> [--out <file>]
--   The SavedVariables file is ForeverQuestPlanner.lua of WTF/Account/<ACCOUNT>/SavedVariables in the game folder.

local T = {}

T.ANON_NAME, T.ANON_REALM = "Testchar", "Testrealm"
T.LATE_FACTOR, T.LATE_MARGIN = 1.5, 60 -- a step is listed when actual > planned × factor + margin (s)
T.SPOT_YARDS = 50 -- time on the spot: from the first position this close to the step's last one
T.DETOUR_RATIO, T.DETOUR_YARDS = 1.5, 200 -- a detour: walked / straight line above, walk above
T.JUMP_YARDS, T.JUMP_SECONDS = 300, 10 -- a jump: farther than, in less than
T.ADAPT_PAIR = 30 -- two adaptive checks closer than this (s)
T.GAP = 60 -- no entry for longer than this (s), out of rest and out of an instance
T.KILL_GRACE = 3 -- XP this long after the end of a fight still comes from it (s)
-- Positions recorded at a flight's start or end, a teleport or a load: a long move there is expected.
T.MOVE_EVENTS = { PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true, UNIT_SPELLCAST_SUCCEEDED = true,
  PLAYER_ENTERING_WORLD = true }

-- The saved data, loaded as data: no global reachable from the file (OWASP Deserialization Cheat Sheet).
function T.Load(path)
  local chunk, err = loadfile(path)
  if not chunk then return nil, err end
  local env = {}
  setfenv(chunk, env)
  local ok, e = pcall(chunk)
  if not ok then return nil, "the file is not saved data: " .. tostring(e) end
  return env
end

-- One line of a slot: an entry (time, kind, fields in their order), or a line of the former trace (no TAB).
function T.Parse(line, slot, n)
  local e = { slot = slot, n = n, line = line }
  if not line:find("\t", 1, true) then
    e.kind, e.text = "legacy", line
    return e
  end
  local parts = {}
  for p in (line .. "\t"):gmatch("([^\t]*)\t") do parts[#parts + 1] = p end
  e.t, e.kind, e.f, e.keys = tonumber(parts[1]), parts[2], {}, {}
  for i = 3, #parts do
    local k, v = parts[i]:match("^([^=]+)=(.*)$")
    if k then
      e.f[k] = v
      e.keys[#e.keys + 1] = k
    end
  end
  return e
end

local function Epoch(date)
  local y, mo, d, h, mi, s = (date or ""):match("^(%d+)%-(%d+)%-(%d+) (%d+):(%d+):(%d+)$")
  if not y then return nil end
  return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h),
    min = tonumber(mi), sec = tonumber(s) })
end

-- The entries of both slots in order, each with its session and an absolute time (`abs`), and the sessions.
function T.Entries(previous, current)
  local all, sessions = {}, {}
  local session, base, last = nil, 0, 0
  for _, slot in ipairs({ { "previous", previous }, { "current", current } }) do
    for n, line in ipairs(slot[2]) do
      local e = T.Parse(line, slot[1], n)
      if e.kind == "session" then
        base = Epoch(e.f.date) or last
        session = { n = #sessions + 1, slot = slot[1], date = e.f.date, duration = 0 }
        sessions[#sessions + 1] = session
      end
      e.session = session
      if e.kind == "reload" or e.kind == "rotate" then
        e.abs = last -- written at the load, before the session mark of the new session
      elseif e.t then
        e.abs = base + e.t
        last = e.abs
        if session and e.t > session.duration then session.duration = e.t end
      end
      all[#all + 1] = e
    end
  end
  return all, sessions
end

local function Num(v) return tonumber(v) end

local function Dist(a, b)
  if not (a and b) or a.c ~= b.c then return nil end
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

local function Pos(e)
  local x, y = Num(e.f.x), Num(e.f.y)
  if not (x and y) then return nil end
  return { c = e.f.c, x = x, y = y, abs = e.abs, t = e.t, why = e.f.why, session = e.session }
end

-- Session time as +mm:ss.d (or +h:mm:ss.d).
function T.Clock(t)
  if not t then return "" end
  local h, m, s = math.floor(t / 3600), math.floor(t % 3600 / 60), t % 60
  if h > 0 then return string.format("+%d:%02d:%04.1f", h, m, s) end
  return string.format("+%02d:%04.1f", m, s)
end

local function Round(v) return v and string.format("%.0f", v) or "?" end

-- The summaries' figures (contracts/trace-format.md "Summaries").
function T.Analyse(all)
  local out = { steps = {}, order = {}, jumps = {}, recomputes = {}, pairs = 0, deaths = {}, gaps = {},
    xp = { kills = 0, quests = 0, total = 0 }, positions = {}, kinds = {}, legacy = 0, stats = {} }
  local plan, byIndex, gen, legStart = {}, {}, 0, nil
  local focus, lastMark, lastAdapt, lastPos, prev, resting = nil, nil, nil, nil, nil, false
  -- in a fight (or the time it ended), in an instance (the game gives no position there)
  local fighting, fightEnd, inInstance = false, nil, false
  local lastLoad -- the last entering world: the positions just after it may be read before the map is set
  -- The step an `rb` entry names: by its key, else by its index in the current plan (travel, bind, fm...
  -- steps have no key). Returns its identity, its name in the report and its plan entry.
  local function Step(f)
    local i = Num(f.i)
    local p = (f.step and plan[f.step]) or (i and byIndex[i])
    if f.step then return f.step, f.step, p end
    if not p then return nil end
    return p.kind .. "#" .. i .. "@" .. gen, p.kind .. " #" .. i .. (p.text and (" " .. p.text) or ""), p
  end
  for _, e in ipairs(all) do
    out.kinds[e.kind] = (out.kinds[e.kind] or 0) + 1
    local f = e.f or {}
    if e.kind == "session" then fighting, fightEnd, inInstance = false, nil, false end
    if e.kind == "legacy" then
      out.legacy = out.legacy + 1
    else
      if prev and prev.session == e.session and e.t and prev.t and e.t - prev.t > T.GAP and not resting
        and not inInstance then
        out.gaps[#out.gaps + 1] = { session = e.session, from = prev.t, to = e.t }
      end
      if e.t then prev = e end
    end
    if e.kind == "session" then lastPos, lastAdapt = nil, nil end
    if e.kind == "stats" then out.stats[#out.stats + 1] = e end
    if e.kind == "plan" then
      local i = Num(f.i)
      if i == 1 then
        -- a new plan: its keyless steps are new ones; those of the former plan not ended were replaced
        for _, s in ipairs(out.order) do
          if s.keyless and not s.done then s.replaced = true end
        end
        plan, byIndex, gen, legStart = {}, {}, gen + 1, nil
      end
      if i then
        byIndex[i] = { i = i, at = Num(f.at), kind = f.kind, key = f.key, text = f.text }
        if f.key then plan[f.key] = byIndex[i] end
      end
    elseif e.kind == "rb" and f.k == "focus" then
      local id, name, p = Step(f)
      if p and p.kind == "travel" then
        legStart = legStart or e.abs -- the step the travel leads to starts with it
      elseif id then
        local s = out.steps[id]
        local before = p and byIndex[p.i - 1]
        local planned = p and p.at and (p.at - (before and before.at or 0))
        if not s then
          s = { key = name, kind = p and p.kind or "?", start = legStart or e.abs, keyless = not f.step,
            planned = planned }
          out.steps[id] = s
          out.order[#out.order + 1] = s
        elseif focus ~= s and not s.done then
          -- focused again after another step (a recompute put it later): timed from now, as the new plan has it
          s.start, s.planned = legStart or e.abs, planned
        end
        legStart = nil
        focus = s
      end
    elseif e.kind == "rb" and f.k == "mark" and (f.text or ""):match("^done") then
      local id, name, p = Step(f)
      if id and not (p and p.kind == "travel") then
        local s = out.steps[id]
        if not s then
          s = { key = name, kind = p and p.kind or "?", start = lastMark or e.abs, keyless = not f.step }
          out.steps[id] = s
          out.order[#out.order + 1] = s
        end
        s.done = e.abs
        lastMark = e.abs
      end
    elseif e.kind == "rb" and (f.k == "replan" or f.k == "adapt") then
      out.recomputes[#out.recomputes + 1] = e
      if f.k == "adapt" then
        if lastAdapt and e.abs and lastAdapt.abs and e.abs - lastAdapt.abs < T.ADAPT_PAIR then
          out.pairs = out.pairs + 1
        end
        lastAdapt = e
      end
    elseif e.kind == "xp" then
      local d = Num(f.d) or 0
      out.xp.total = out.xp.total + d
      -- a kill: the target seen dead, or XP in a fight or just after it (in a group the creature is rarely
      -- the player's target)
      if f.npc or fighting or (fightEnd and e.abs and e.abs - fightEnd <= T.KILL_GRACE) then
        out.xp.kills = out.xp.kills + d
      end
    elseif e.kind == "ev" and f.e == "QUEST_TURNED_IN" then
      out.xp.quests = out.xp.quests + (Num(f.a2) or 0)
    elseif e.kind == "ev" and f.e == "PLAYER_UPDATE_RESTING" then
      resting = f.rest == "true"
    elseif e.kind == "ev" and f.e == "PLAYER_REGEN_DISABLED" then
      fighting = true
    elseif e.kind == "ev" and f.e == "PLAYER_REGEN_ENABLED" then
      fighting, fightEnd = false, e.abs
    end
    if f.inst then inInstance = f.inst ~= "none" end
    if (e.kind == "pos" and f.why == "PLAYER_ENTERING_WORLD")
      or (e.kind == "ev" and f.e == "PLAYER_ENTERING_WORLD") then
      lastLoad = e.abs
    end
    if e.kind == "pos" and f.rest then resting = f.rest == "true" end
    -- a position in an instance is stale (the entrance's): left out
    local p = e.kind == "pos" and not inInstance and Pos(e)
    if p then
      if lastPos and lastPos.session == p.session then
        local d = Dist(lastPos, p)
        if d and d > T.JUMP_YARDS and p.t - lastPos.t < T.JUMP_SECONDS and not T.MOVE_EVENTS[lastPos.why or ""]
          and not T.MOVE_EVENTS[p.why or ""] and not (lastLoad and p.abs and p.abs - lastLoad < T.JUMP_SECONDS) then
          out.jumps[#out.jumps + 1] = { session = p.session, from = lastPos.t, to = p.t, d = d }
        end
      end
      lastPos = p
      out.positions[#out.positions + 1] = p
    end
    if (e.kind == "pos" and f.why == "PLAYER_DEAD") or (e.kind == "ev" and f.e == "PLAYER_DEAD") then
      out.deaths[#out.deaths + 1] = { session = e.session, t = e.t, step = focus and not focus.done and focus.key,
        pos = p or lastPos, inInstance = inInstance }
    end
  end
  -- per step: the positions while it went on
  for _, s in ipairs(out.order) do
    local stop = s.done or math.huge
    local ps = {}
    for _, p in ipairs(out.positions) do
      if p.abs and s.start and p.abs >= s.start and p.abs <= stop then ps[#ps + 1] = p end
    end
    if #ps > 0 then
      local lastP = ps[#ps]
      if s.done then
        for _, p in ipairs(ps) do
          local d = Dist(p, lastP)
          if d and d <= T.SPOT_YARDS then
            s.spot = s.done - p.abs
            break
          end
        end
      end
      local walked = 0
      for i = 2, #ps do walked = walked + (Dist(ps[i - 1], ps[i]) or 0) end
      s.walked, s.straight = walked, Dist(ps[1], lastP)
    end
  end
  return out
end

local function Row(cells) return "| " .. table.concat(cells, " | ") .. " |" end

-- The report of a character (names not yet replaced).
local function Write(char, all, sessions, a)
  local L = {}
  local function W(s) L[#L + 1] = s end
  W("# Session trace report: " .. char)
  W("")
  W("- Sessions: " .. #sessions)
  for _, s in ipairs(sessions) do
    W(string.format("  - Session %d (%s): %s, %s long", s.n, s.slot, s.date or "?", T.Clock(s.duration)))
  end
  W("- Legacy lines: " .. a.legacy)
  local kinds = {}
  for k, n in pairs(a.kinds) do kinds[#kinds + 1] = k .. ": " .. n end
  table.sort(kinds)
  W("- Entries per kind: " .. table.concat(kinds, ", "))
  for _, e in ipairs(a.stats) do
    W(string.format("- Stats (session %d): n=%s ms=%s", e.session and e.session.n or 0, e.f.n or "?", e.f.ms or "?"))
  end
  W("- Names replaced: %REPLACED%")
  W("")
  W("## Steps planned vs actual (listed: late or not done)")
  W("")
  W(Row({ "step", "kind", "planned (s)", "actual (s)" }))
  W(Row({ "---", "---", "---", "---" }))
  for _, s in ipairs(a.order) do
    local actual = s.done and s.start and s.done - s.start
    local late = actual and s.planned and actual > s.planned * T.LATE_FACTOR + T.LATE_MARGIN
    if late or not s.done then
      W(Row({ s.key, s.kind, Round(s.planned), actual and Round(actual) or s.replaced and "replaced" or "not done" }))
    end
  end
  W("")
  W("## Time on the spot (steps ended)")
  W("")
  W(Row({ "step", "on the spot (s)" }))
  W(Row({ "---", "---" }))
  for _, s in ipairs(a.order) do
    if s.spot then W(Row({ s.key, Round(s.spot) })) end
  end
  W("")
  W("## Detours (walked vs straight line)")
  W("")
  W(Row({ "step", "walked (yd)", "straight (yd)" }))
  W(Row({ "---", "---", "---" }))
  for _, s in ipairs(a.order) do
    if s.walked and s.walked > T.DETOUR_YARDS and s.walked > (s.straight or 0) * T.DETOUR_RATIO then
      W(Row({ s.key, Round(s.walked), Round(s.straight) }))
    end
  end
  W("")
  W("## Jumps of position (no flight, teleport or load)")
  W("")
  W(Row({ "session", "from", "to", "yards" }))
  W(Row({ "---", "---", "---", "---" }))
  for _, j in ipairs(a.jumps) do
    W(Row({ j.session and j.session.n or "?", T.Clock(j.from), T.Clock(j.to), Round(j.d) }))
  end
  W("")
  W("## Recomputes and adaptive checks")
  W("")
  W("Adaptive checks less than " .. T.ADAPT_PAIR .. " s apart: " .. a.pairs)
  W("")
  for _, e in ipairs(a.recomputes) do
    W(string.format("- session %s %s %s: %s", e.session and e.session.n or "?", T.Clock(e.t), e.f.k, e.f.text or ""))
  end
  W("")
  W("## Deaths")
  W("")
  W(Row({ "session", "time", "step", "position" }))
  W(Row({ "---", "---", "---", "---" }))
  for _, d in ipairs(a.deaths) do
    W(Row({ d.session and d.session.n or "?", T.Clock(d.t), d.step or "-",
      d.inInstance and "in instance" or d.pos and string.format("%.0f, %.0f", d.pos.x, d.pos.y) or "?" }))
  end
  W("")
  W("## Experience by source")
  W("")
  local hours = 0
  for _, s in ipairs(sessions) do hours = hours + s.duration / 3600 end
  local function PerHour(v) return hours > 0 and Round(v / hours) or "-" end
  local other = math.max(0, a.xp.total - a.xp.kills - a.xp.quests)
  W(Row({ "source", "XP", "XP per hour" }))
  W(Row({ "---", "---", "---" }))
  W(Row({ "Kills", Round(a.xp.kills), PerHour(a.xp.kills) }))
  W(Row({ "Quests", Round(a.xp.quests), PerHour(a.xp.quests) }))
  W(Row({ "Other", Round(other), PerHour(other) }))
  W("")
  W("## Gaps (no entry for over " .. T.GAP .. " s, out of rest and of an instance)")
  W("")
  W(Row({ "session", "from", "to", "seconds" }))
  W(Row({ "---", "---", "---", "---" }))
  for _, g in ipairs(a.gaps) do
    W(Row({ g.session and g.session.n or "?", T.Clock(g.from), T.Clock(g.to), Round(g.to - g.from) }))
  end
  W("")
  W("## Timeline")
  W("")
  W("Session time, slot and line, kind, fields.")
  W("")
  W("```text")
  for _, e in ipairs(all) do
    local fields = {}
    for _, k in ipairs(e.keys or {}) do fields[#fields + 1] = k .. "=" .. e.f[k] end
    local what = e.kind == "legacy" and ("legacy " .. e.text) or (e.kind .. " " .. table.concat(fields, " "))
    W(string.format("%-10s %s:%d  %s", T.Clock(e.t), e.slot, e.n, what))
  end
  W("```")
  return table.concat(L, "\n") .. "\n"
end

-- Every whole-word occurrence of `name` replaced by `by`; returns the text and the count.
local function Replace(text, name, by)
  if not name or name == "" or name == by then return text, 0 end
  return text:gsub("%f[%w]" .. name:gsub("%p", "%%%0") .. "%f[%W]", by)
end

-- The report of `char` ("Name-Realm") from the loaded saved data; or nil and why.
function T.Report(data, char)
  local settings = type(data) == "table" and data.ForeverQuestPlannerSettings
  local c = type(settings) == "table" and type(settings.chars) == "table" and settings.chars[char]
  if type(c) ~= "table" then return nil, "no saved data for the character " .. tostring(char) end
  local trace = type(c.trace) == "table" and c.trace or {}
  local previous = type(trace.previous) == "table" and trace.previous or {}
  local current = type(trace.current) == "table" and trace.current or {}
  if type(c.roadbookTrace) == "table" then previous = c.roadbookTrace end -- not migrated yet: the former trace
  if #previous + #current == 0 then return nil, "no trace for the character " .. tostring(char) end
  local all, sessions = T.Entries(previous, current)
  local text = Write(char, all, sessions, T.Analyse(all))
  local name, realm = char:match("^([^-]+)%-(.+)$")
  local n1, n2
  text, n1 = Replace(text, name, T.ANON_NAME)
  text, n2 = Replace(text, realm, T.ANON_REALM)
  local replaced = n1 + n2
  text = text:gsub("%%REPLACED%%", tostring(replaced))
  return text, replaced
end

-- Command line; returns the exit status.
function T.Main(args)
  local file, char, out
  local i = 1
  while args[i] do
    local a = args[i]
    if a == "--char" or a == "--out" then
      local v = args[i + 1]
      if not v then
        io.stderr:write(a .. ": a value is missing\n")
        return 1
      end
      if a == "--char" then char = v else out = v end
      i = i + 1
    elseif not file then
      file = a
    else
      io.stderr:write("unexpected argument: " .. a .. "\n")
      return 1
    end
    i = i + 1
  end
  if not (file and char) then
    io.stderr:write("usage: lua5.1 tools/trace.lua <SavedVariables file> --char <Name-Realm> [--out <file>]\n")
    return 1
  end
  local data, err = T.Load(file)
  local text
  if data then text, err = T.Report(data, char) end
  if not text then
    io.stderr:write(tostring(err) .. "\n")
    return 1
  end
  if out then
    local f, e = io.open(out, "w")
    if not f then
      io.stderr:write(tostring(e) .. "\n")
      return 1
    end
    f:write(text)
    f:close()
  else
    io.write(text)
  end
  return 0
end

if arg and arg[0] and arg[0]:match("trace%.lua$") then os.exit(T.Main(arg)) end
return T
