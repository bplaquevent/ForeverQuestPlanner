-- Forever Quest Planner: the session trace's store (specs/008-session-trace): entries, marks, bound, warning
-- window and rotation. What is recorded comes from TraceEvents.lua (game events, positions), the Roadbook
-- (Geo.Trace, Route.lua) and the player's actions (Trace.Action). Format: specs/008-session-trace/contracts.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local addonName, ns = ...
local K, L, Settings = ns.K, ns.L, ns.Settings

local Trace = {}

K.TRACE_MAX = 5000 -- entries of the current trace
K.TRACE_WARN = 0.8 -- share of the maximum that shows the window, and rotates the trace at the next load
K.TRACE_DROP = 0.1 -- share of the maximum dropped at once past it

-- What lasts for the session only.
local session = { origin = nil, warned = false, count = 0, ms = 0 }

-- The trace is recorded (off by default: /fqp trace on).
function Trace.On()
  return Settings().traceOn and true or false
end

-- The character's two traces, made on demand.
function Trace.Slots()
  local st = Settings()
  if type(st.trace) ~= "table" then st.trace = {} end
  local t = st.trace
  t.current = type(t.current) == "table" and t.current or {}
  t.previous = type(t.previous) == "table" and t.previous or {}
  return t
end

-- A value as written in an entry: numbers (integers whole, others with one decimal), booleans, texts without
-- TAB or line break; anything else is left out.
local function Value(v)
  local kind = type(v)
  if kind == "number" then
    if v == math.floor(v) then return string.format("%.0f", v) end
    return string.format("%.1f", v)
  elseif kind == "boolean" then
    return tostring(v)
  elseif kind == "string" then
    return (v:gsub("[\t\r\n]", " "))
  end
end

local function Now()
  return type(GetTime) == "function" and GetTime() or 0
end

-- One entry: time since the session mark, kind, then key=value (the keys of `order` first, the others sorted).
local function Encode(kind, fields, order)
  session.origin = session.origin or Now()
  local parts = { string.format("%.1f", Now() - session.origin), kind }
  local seen = {}
  local function Put(k)
    local v = Value(fields[k])
    if v and not seen[k] then parts[#parts + 1] = k .. "=" .. v end
    seen[k] = true
  end
  for _, k in ipairs(order or {}) do Put(k) end
  local rest = {}
  for k in pairs(fields or {}) do
    if not seen[k] and type(k) == "string" then rest[#rest + 1] = k end
  end
  table.sort(rest)
  for _, k in ipairs(rest) do Put(k) end
  return table.concat(parts, "\t")
end

-- The window telling the trace is nearly full, with a button to reload (FR-008).
function Trace.Warn()
  session.warned = true
  local cur = Trace.Slots().current
  StaticPopup_Show("FQP_TRACE_FULL", string.format("%d %%", math.floor(#cur * 100 / K.TRACE_MAX)))
end

-- Appends an entry, whether the trace is on or not (marks): past the maximum, the oldest entries are
-- dropped at once with a mark (FR-007); the window shows at the warning threshold.
function Trace.Mark(kind, fields, order)
  local cur = Trace.Slots().current
  cur[#cur + 1] = Encode(kind, fields or {}, order)
  session.count = session.count + 1
  local max = K.TRACE_MAX
  if #cur > max then
    local n = math.max(1, math.floor(max * K.TRACE_DROP))
    local keep = #cur - n
    for i = 1, keep do cur[i] = cur[i + n] end
    for i = #cur, keep + 1, -1 do cur[i] = nil end
    cur[#cur + 1] = Encode("dropped", { n = n })
    Trace.Warn()
  elseif #cur >= max * K.TRACE_WARN then
    if not session.warned then Trace.Warn() end
  else
    session.warned = false
  end
end

-- Appends an entry when the trace is on; the time spent is measured for the stats mark (SC-002).
function Trace.Add(kind, fields, order)
  if not Trace.On() then return end
  local clock = type(debugprofilestop) == "function" and debugprofilestop
  local t0 = clock and clock()
  Trace.Mark(kind, fields, order)
  if t0 then session.ms = session.ms + (clock() - t0) end
end

-- An action of the player in the addon (FR-004).
function Trace.Action(what, fields)
  local f = { what = what }
  for k, v in pairs(fields or {}) do f[k] = v end
  Trace.Add("act", f, { "what" })
end

-- A question of the addon (a StaticPopup definition): its answers recorded as actions, then handled as before.
-- OnCancel's third argument tells why it closed when no button was clicked (timeout, another window...).
local ANSWERS = { OnAccept = "accept", OnAlt = "alt", OnCancel = "cancel" }
function Trace.Popup(name, def)
  for handler, button in pairs(ANSWERS) do
    local own = def[handler]
    def[handler] = function(self, data, reason)
      Trace.Action("answer", { popup = name, button = button,
        reason = handler == "OnCancel" and reason ~= "clicked" and reason or nil })
      if own then return own(self, data, reason) end
    end
  end
  return def
end

-- The session mark: the time origin of the entries that follow.
function Trace.Session()
  session.origin = Now()
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  Trace.Add("session", { date = date and date("%Y-%m-%d %H:%M:%S"), level = UnitLevel("player"),
    version = meta and meta(addonName, "Version") }, { "date", "level", "version" })
end

-- At login: a current trace past the warning threshold becomes the previous one (logrotate), else the trace
-- goes on with a reload mark (FR-009); then the session mark.
function Trace.Load()
  session.warned, session.count, session.ms = false, 0, 0
  session.origin = Now()
  local saved = Settings().trace
  local cur = type(saved) == "table" and type(saved.current) == "table" and saved.current
  if cur and #cur >= K.TRACE_MAX * K.TRACE_WARN then
    saved.previous, saved.current = cur, {}
    Trace.Add("rotate", { n = #cur })
  elseif cur and #cur > 0 then
    Trace.Add("reload", { n = #cur })
  end
  if Trace.On() then Trace.Session() end
end

-- At logout: the entries of the session and the average time of one, in ms (SC-002).
function Trace.Stats()
  local n = session.count
  Trace.Add("stats", { n = n, ms = string.format("%.4f", n > 0 and session.ms / n or 0) }, { "n", "ms" })
end

-- /fqp trace clear: both traces emptied.
function Trace.Clear()
  Settings().trace = { current = {}, previous = {} }
  session.warned = false
end

StaticPopupDialogs["FQP_TRACE_FULL"] = Trace.Popup("FQP_TRACE_FULL", {
  text = L["The session trace is %s full.\n\nReload the interface to write it to disk: a new trace then " ..
    "starts and this one is kept as the previous one. Past its maximum, its oldest entries are dropped."],
  button1 = L["Reload"],
  button2 = CLOSE or L["Close"],
  OnAccept = function() ReloadUI() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
})

-- Shared with the next files.
ns.Trace = Trace
