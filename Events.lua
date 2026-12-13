-- Forever Quest Planner: game events and slash commands.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local addonName, ns = ...
local CP, CreateMinimapButton, ExportAndSave, Geo = ns.CP, ns.CreateMinimapButton, ns.ExportAndSave, ns.Geo
local InitDeps, K = ns.InitDeps, ns.K
local L, OnWaypointChanged, PlayerPos, Print, Color = ns.L, ns.OnWaypointChanged, ns.PlayerPos, ns.Print, ns.Color
local Refresh = ns.Refresh
local ScheduleSnapshot, Settings, Snapshot, State = ns.ScheduleSnapshot, ns.Settings, ns.Snapshot, ns.State
local ToggleMainFrame, MarkScanDirty = ns.ToggleMainFrame, ns.MarkScanDirty
local EraseData, LearnedChar, PrepareSaved = ns.EraseData, ns.LearnedChar, ns.PrepareSaved
local DropFormer, RestoreFormer = ns.DropFormer, ns.RestoreFormer
local Guard = ns.Guard
local Trace, TraceEvents = ns.Trace, ns.TraceEvents

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f.ready = false -- the saved data is not ready before ADDON_LOADED
f.resetAllowed = false -- disabled by a failed migration: /fqp reset [all] still works
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("QUEST_LOG_UPDATE")
f:RegisterEvent("QUEST_ACCEPTED")
f:RegisterEvent("QUEST_REMOVED")
f:RegisterEvent("QUEST_TURNED_IN")
f:RegisterEvent("PLAYER_LEVEL_UP")
-- Reputation and profession changes can unlock quests: rescan (batched, they can fire often).
pcall(f.RegisterEvent, f, "UPDATE_FACTION")
pcall(f.RegisterEvent, f, "SKILL_LINES_CHANGED")
f:RegisterEvent("TAXIMAP_OPENED")
f:RegisterEvent("QUEST_DATA_LOAD_RESULT") -- quest tags (QuestTags.lua)
-- Service shortcuts (vendor, repair, class trainer): the Roadbook step is done when the NPC window opens.
pcall(f.RegisterEvent, f, "MERCHANT_SHOW")
pcall(f.RegisterEvent, f, "TRAINER_SHOW")
pcall(f.RegisterEvent, f, "BANKFRAME_OPENED")
pcall(f.RegisterEvent, f, "MAIL_SHOW")
pcall(f.RegisterEvent, f, "USER_WAYPOINT_UPDATED")
f:RegisterEvent("PLAYER_LOGOUT")
pcall(f.RegisterEvent, f, "HEARTHSTONE_BOUND")
pcall(f.RegisterEvent, f, "PLAYER_CONTROL_LOST")
pcall(f.RegisterEvent, f, "PLAYER_CONTROL_GAINED")
pcall(f.RegisterEvent, f, "ZONE_CHANGED_NEW_AREA")
pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
-- Hearthstone and class teleports: cooldowns, runes, spells learned (checked while a Roadbook is followed).
pcall(f.RegisterEvent, f, "SPELL_UPDATE_COOLDOWN")
pcall(f.RegisterEvent, f, "BAG_UPDATE_COOLDOWN")
pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED")
pcall(f.RegisterEvent, f, "SPELLS_CHANGED")
if f.RegisterUnitEvent then
  pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
else
  pcall(f.RegisterEvent, f, "UNIT_SPELLCAST_SUCCEEDED")
end
-- Event -> handler(event, ...).
local handlers = {}

local function On(events, handler)
  for _, event in ipairs(events) do handlers[event] = handler end
end

-- The window is shown, on a tab other than `except` (if given).
local function WindowShown(except)
  return State.mainFrame and State.mainFrame:IsShown() and State.currentTab ~= except
end

-- The saved variables are loaded: migrated to the current structure before anything reads them. Until
-- they are ready, no other event reaches the addon (the login tells what happened).
On({ "ADDON_LOADED" }, function(_, name)
  if name ~= addonName then return end
  f:UnregisterEvent("ADDON_LOADED")
  local ok, saved = Guard(PrepareSaved)
  f.saved = ok and saved or { state = "failed", error = "PrepareSaved" } -- the Guard told the error
  f.ready = f.saved.state == "ok"
end)

On({ "PLAYER_LOGIN" }, function()
  local saved = f.saved
  if saved.state == "failed" then
    f.disabled = L["Forever Quest Planner is disabled (see the message at login): only /fqp reset and /fqp reset " ..
      "all work."]
    f.resetAllowed = true
    f:UnregisterAllEvents()
    local text = L["Forever Quest Planner is disabled: its saved data could not be converted to this " ..
      "version.\nError: %s\nYour data is unchanged, and a copy of it is kept. Ways out, in this order:\n1. " ..
      "Install the previous version of the addon back.\n2. Or wait for a fixed version, and report this " ..
      "error.\n3. Or type /fqp reset: erases every character's settings, quest lists, Roadbooks and captures; " ..
      "what the addon learned in game is kept.\n4. Only if that is not enough, /fqp reset all: also erases what " ..
      "was learned in game (zone passes, teleport arrivals, hearthstone places, mount speeds)."]
    Print(Color("ff4040", text:format(saved.error)))
    return
  end
  if saved.state == "newer" then
    local text = L["Forever Quest Planner is disabled: its saved data was written by a newer version of the " ..
      "addon (data format %d, this version knows up to %d). Install the newer version back; your data is " ..
      "unchanged."]
    f.disabled = text:format(saved.version, saved.current)
    f.resetAllowed = false
    f:UnregisterAllEvents()
    Print(Color("ff4040", f.disabled))
    return
  end
  if saved.formerError then
    local text = L["The copy of your former data still cannot be converted (error: %s): it stays kept. The addon " ..
      "works with the current data."]
    Print(Color("ff8000", text:format(saved.formerError)))
  end
  -- QuestieDB and OpenMap are required: without them (or with an unsupported version) the addon stays off.
  local okD, err = pcall(InitDeps)
  if not okD or err then
    f.disabled = tostring(err)
    f:UnregisterAllEvents()
    Print(Color("ff4040", f.disabled))
    return
  end
  -- Options saved from the settings window or the tabs.
  local st = Settings()
  if st.nearRadius then State.nearRadius = st.nearRadius end
  if st.availFilter then State.availFilter = st.availFilter end
  Guard(Geo.ApplyParams)
  local okM, errM = pcall(Geo.MapInit) -- the Roadbook on OpenMap's map (RoadbookMap.lua)
  if not okM then Print(L["Map drawing error: "] .. tostring(errM)) end
  CreateMinimapButton()
  Guard(Geo.QuestLogButtonInit) -- "+ Roadbook" in the game's quest log (UI/QuestLogHook.lua)
  C_Timer.NewTicker(K.PASS_TICK, function()
    Guard(Geo.PassTick) -- zone passes learned on foot
    Guard(Geo.LearnMountSpeed)
  end)
  C_Timer.NewTicker(K.ADAPT_TICK, function() Guard(CP.AdaptCheck) end) -- adaptive following (Roadbook.lua)
  if CP.CHECKPOINT_TOGGLE.get() then CP.CreateCheckpointButton() end
  ScheduleSnapshot()
  CP.ScheduleResume() -- the saved Roadbook is followed again, unless paused
  if saved.askFormer then StaticPopup_Show("FQP_FORMER_DATA") end
  Guard(Trace.Load) -- the session trace: rotated or marked (Trace.lua)
  if Trace.On() then Guard(TraceEvents.Start) end
end)

On({ "PLAYER_LOGOUT" }, function()
  Snapshot()
  Guard(Trace.Stats)
end)

On({ "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED", "SPELLS_CHANGED" }, function(event)
  Geo.ForgetTeleportDests()
  Guard(CP.ScheduleRecallCheck, 3)
  if event == "BAG_UPDATE_DELAYED" then
    Guard(CP.OnGameEvent, event) -- source item looted
    local ok, changed = Guard(ns.StartItemsChanged) -- item starting a quest looted or lost
    if ok and changed then
      MarkScanDirty()
      if WindowShown() then C_Timer.After(0.5, Refresh) end
    end
  end
end)

On({ "HEARTHSTONE_BOUND" }, function(event)
  -- New inn: position of the innkeeper targeted by the Roadbook if it is that one, otherwise ours.
  local s = CP.focused
  local planned = s and s.kind == "bind" and CP.IsStepFocused(s) and CP.AtStep(s)
  local p = planned and s.p or PlayerPos()
  Guard(Geo.RecordBind, p)
  if planned then
    C_Timer.After(0.5, function() Guard(Geo.RestampRecalls) end)
  else
    Guard(CP.ScheduleRecallCheck, 3) -- another bind location: the route is adapted
  end
  Guard(CP.OnGameEvent, event)
  if WindowShown() then C_Timer.After(0.5, Refresh) end
end)

On({ "UNIT_SPELLCAST_SUCCEEDED" }, function(_, unit, _, spellID)
  local e = K.RECALL_BY_SPELL[spellID]
  if unit == "player" and (spellID == K.HEARTH_SPELL or e) then
    local key = e and spellID or "hearth"
    Guard(CP.RecallCast, key)
    C_Timer.After(5, function()
      if e and not e.bind then
        Guard(Geo.RecordTeleport, spellID, PlayerPos()) -- the real arrival of this teleport
      else
        local name = GetBindLocation and GetBindLocation()
        local st = LearnedChar().bind
        if not (st and st.name == name) then Guard(Geo.RecordBind, PlayerPos()) end
      end
      Guard(CP.OnGameEvent, "FQP_HEARTH_ARRIVED", key)
      Guard(CP.RecallArrived)
    end)
  end
end)

On({ "PLAYER_CONTROL_LOST" }, function()
  C_Timer.After(0.5, function()
    if UnitOnTaxi and UnitOnTaxi("player") and not f.onTaxi then
      f.onTaxi = true
      Guard(CP.OnGameEvent, "FQP_TAXI_TAKEOFF")
    end
  end)
end)

On({ "PLAYER_CONTROL_GAINED" }, function()
  if f.onTaxi then
    f.onTaxi = nil
    C_Timer.After(1, function() Guard(CP.OnGameEvent, "FQP_TAXI_LANDED") end)
  end
end)

On({ "UPDATE_FACTION", "SKILL_LINES_CHANGED" }, function(event)
  if event == "SKILL_LINES_CHANGED" then
    Guard(ns.PlayerSkills, true) -- read again: a "raise the skill" step may be done
    Guard(CP.OnGameEvent, event)
  end
  if not f.rescanPending then
    f.rescanPending = true
    C_Timer.After(10, function()
      f.rescanPending = nil
      MarkScanDirty()
      if WindowShown("xp") then Refresh() end
    end)
  end
end)

On({ "QUEST_DATA_LOAD_RESULT" }, function(_, questID)
  ns.QuestDataLoaded(questID)
end)

On({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }, function()
  Guard(CP.OnGameEvent, "ZONE_CHANGED_NEW_AREA")
end)

On({ "USER_WAYPOINT_UPDATED" }, function()
  OnWaypointChanged()
  C_Timer.After(0.2, function() Guard(CP.RefreshButton) end)
  if WindowShown() then C_Timer.After(0.1, Refresh) end
end)

On({ "TAXIMAP_OPENED", "MERCHANT_SHOW", "TRAINER_SHOW", "BANKFRAME_OPENED", "MAIL_SHOW" }, function(event, ...)
  Guard(CP.OnGameEvent, event, ...)
end)

-- The quest log or the level changed.
On({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }, function(event, ...)
  ScheduleSnapshot()
  State.abandonIds = nil -- recommendations for abandoning computed again on the next display
  Guard(CP.OnGameEvent, event, ...)
  if event == "QUEST_LOG_UPDATE" then
    if State.mainFrame and State.mainFrame:IsShown() and State.currentTab == "groups" and not f.pendingRefresh then
      f.pendingRefresh = true
      C_Timer.After(1, function()
        f.pendingRefresh = nil
        Refresh()
      end)
    end
    return
  end
  MarkScanDirty()
  if WindowShown("export") then C_Timer.After(0.5, Refresh) end
end)

f:SetScript("OnEvent", function(_, event, ...)
  if not f.ready and event ~= "ADDON_LOADED" and event ~= "PLAYER_LOGIN" then return end
  local handler = handlers[event]
  if handler then handler(event, ...) end
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------
-- Confirmation of /fqp reset (the characters' data) and /fqp reset all (what was learned too).
local function ResetPopup(text, learned)
  return {
    text = text,
    button1 = L["Erase"],
    button2 = CANCEL or L["Cancel"],
    OnAccept = function()
      if CP.RefuseWhileComputing() then return end
      EraseData(true, learned)
      ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
  }
end
StaticPopupDialogs["FQP_RESET"] = Trace.Popup("FQP_RESET", ResetPopup(
  L["Erase the characters' saved data?\n\nFor EVERY character: settings and window positions, quest " ..
  "lists and Roadbooks, and the captures. What the addon learned in game (zone passes, teleport " ..
  "arrivals, hearthstone places, mount speeds) is kept. This cannot be undone. The interface is then reloaded."],
  false))
StaticPopupDialogs["FQP_RESET_ALL"] = Trace.Popup("FQP_RESET_ALL", ResetPopup(
  L["Erase ALL the data saved by Forever Quest Planner?\n\nFor EVERY character: settings and window " ..
  "positions, quest lists and Roadbooks, and the captures. What the addon learned in game (zone " ..
  "passes, teleport arrivals, hearthstone places, mount speeds) is erased TOO. This cannot be " ..
  "undone. The interface is then reloaded."], true))
-- A copy kept by a failed migration can be converted by this version, and the player erased their data
-- since: get it back in place of the current data? Only the two buttons answer (asked again at the next
-- login otherwise); the copy is deleted either way.
StaticPopupDialogs["FQP_FORMER_DATA"] = Trace.Popup("FQP_FORMER_DATA", {
  text = L["A copy of your former data was kept when an update could not convert it; it can now be " ..
    "converted.\n\nGet it back in place of the current data? The current data of every character (settings, quest " ..
    "lists, Roadbooks) and what was learned in game since are then replaced, and the interface is reloaded. " ..
    "Whatever the answer, the copy is then deleted."],
  button1 = L["Get it back"],
  button2 = L["Keep current data"],
  OnAccept = function()
    RestoreFormer()
    ReloadUI()
  end,
  OnCancel = function() DropFormer() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = false,
  preferredIndex = 3,
})
SLASH_FOREVERQUESTPLANNER1 = "/fqp"
SlashCmdList.FOREVERQUESTPLANNER = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if f.disabled and not (f.resetAllowed and (msg == "reset" or msg == "reset all")) then
    Print(Color("ff4040", f.disabled))
    return
  end
  Trace.Action("cmd", { cmd = msg:match("^%S+") })
  if msg == "save" then
    ExportAndSave()
  elseif msg == "hearth" or msg == "foyer" then
    local st = Settings()
    st.noHearth = not st.noHearth or nil
    Print(st.noHearth and L["Hearthstone ignored by the Roadbook."] or L["Hearthstone used by the Roadbook."])
    Refresh()
  elseif msg == "teleport" or msg == "teleports" or msg == "tp" then
    local st = Settings()
    st.noRecallSpells = not st.noRecallSpells or nil
    Print(st.noRecallSpells and L["Class teleports ignored by the Roadbook."]
      or L["Class teleports used by the Roadbook."])
    Refresh()
  elseif msg == "icon" then
    local s = Settings()
    s.hideMinimap = not s.hideMinimap
    if State.minimapButton then State.minimapButton:SetShown(not s.hideMinimap) end
    Print(s.hideMinimap and L["Minimap icon hidden."] or L["Minimap icon shown."])
  elseif msg == "abandon" then
    ToggleMainFrame("groups")
  elseif msg == "near" or msg == "around" or msg == "autour" then
    ToggleMainFrame("near")
  elseif msg == "xp" or msg == "roadbook" then
    ToggleMainFrame("xp")
  elseif msg == "log" or msg == "journal" or msg == "afaire" or msg == "todo" then
    ToggleMainFrame("groups")
  elseif msg == "available" or msg == "dispo" then
    ToggleMainFrame("avail")
  elseif msg == "settings" or msg == "config" or msg == "reglages" or msg == "réglages" then
    Geo.ToggleSettings()
  elseif msg == "passes" or msg == "passages" then
    local learned, all = #Geo.LearnedPasses(), #Geo.Passes()
    Print(string.format(L["Zone passes: %d learned on foot, %d in all."], learned, all))
  elseif msg == "passes reset" or msg == "passages reset" then
    wipe(Geo.LearnedPasses())
    Geo.PassesChanged()
    Print(L["Learned zone passes forgotten."])
  elseif msg == "export" then
    ToggleMainFrame("export")
  elseif msg == "trace on" then
    Settings().traceOn = true
    Trace.Session()
    Trace.Add("on")
    Guard(TraceEvents.Start)
    Print(L["Session trace on."])
  elseif msg == "trace off" then
    Trace.Add("off")
    Settings().traceOn = nil
    Guard(TraceEvents.Stop)
    Print(L["Session trace off."])
  elseif msg == "trace clear" then
    Trace.Clear()
    Print(L["Session traces emptied."])
  elseif msg == "trace" then
    local t = Trace.Slots()
    Print(Trace.On() and L["Session trace on."] or L["Session trace off (/fqp trace on to record)."])
    Print(string.format(L["Session trace: %d entries now (maximum %d), %d in the previous one; the last 20:"],
      #t.current, K.TRACE_MAX, #t.previous))
    for i = math.max(1, #t.current - 19), #t.current do Print((t.current[i]:gsub("\t", "  "))) end
  elseif msg == "npc" then
    for _, line in ipairs(Geo.NpcInfo()) do Print(line) end
  elseif msg:sub(1, 6) == "quest " then
    ns.QuestDiag(msg:sub(7))
  elseif msg == "reset" or msg == "reset all" then
    if not CP.RefuseWhileComputing() then StaticPopup_Show(msg == "reset" and "FQP_RESET" or "FQP_RESET_ALL") end
  elseif msg == "dump" then
    Geo.BenchDump()
  else
    ToggleMainFrame()
  end
end
