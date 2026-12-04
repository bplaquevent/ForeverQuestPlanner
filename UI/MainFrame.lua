-- Forever Quest Planner: main window, export to file, minimap button.
-- The names shared between files are published in ns at the end of each file (load order: .toc).

local _, ns = ...
local AddFilterRow, FilterBox, AddStateFilters = ns.AddFilterRow, ns.FilterBox, ns.AddStateFilters
local CONTENT_WIDTH, CP = ns.CONTENT_WIDTH, ns.CP
local CreateFilterPanel, CreateScrollPanel, Geo, K, L = ns.CreateFilterPanel, ns.CreateScrollPanel, ns.Geo, ns.K, ns.L
local LOW_LEVEL_TOGGLE, ParseQuery, Print, Refresh = ns.LOW_LEVEL_TOGGLE, ns.ParseQuery, ns.Print, ns.Refresh
local SelectTab = ns.SelectTab
local Settings, Snapshot, State, StopNearTicker = ns.Settings, ns.Snapshot, ns.State, ns.StopNearTicker
local expandedCategories, journalStates, nearStates = ns.expandedCategories, ns.journalStates, ns.nearStates
local panels = ns.panels
local tabButtons = ns.tabButtons

-- Roadbook tab, options at the top:
--   [                       search                       ]
--   +-------------------------------------------------------------------------------------------+
--   |                                                                          Auto [ ]  [Empty] |
--   +-------------------------------------------------------------------------------------------+
--   Quests
--   N quests (fixed header)
--   (list of the quests, scrolling; the steps are in the panel of the map, RoadbookPanel.lua)
local function CreateRoadbookPanel(f)
  local xp = CreateFilterPanel(f, { onSearch = function(text)
    State.xpQuery = ParseQuery(text)
    Refresh()
  end })
  local function Tooltip(widget, title, text)
    -- Hooked: the widgets keep their own hover scripts.
    widget:HookScript("OnEnter", function(self)
      Geo.ShowTip(self, title, type(text) == "function" and text() or text, "ANCHOR_BOTTOM")
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  -- Options box, the filter box of the other tabs: one row under the search box, the whole width of
  -- the window; "Auto" and "Empty" are created in it.
  local host = FilterBox(xp)
  local rowY = AddFilterRow(xp)
  -- The quests of the list under the box: a fixed header over their own list.
  xp.scroll:Hide()
  local top = K.FILTER_BOX_TOP - host:GetHeight() - 6
  xp.quests = Geo.CreatePane(xp, 12, (f:GetWidth() or 820) - 12, top)
  local function Button(label, w, onClick)
    local b = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
  end

  -- Right end of the box: "Empty" empties the Roadbook (after confirmation).
  local empty = Button(L["Empty"], 80, function() CP.Empty() end)
  empty:SetPoint("RIGHT", host, "TOPRIGHT", -8, rowY)
  Tooltip(empty, L["Empty"], L["Empties the Roadbook: its steps, their progress and the quest list."])

  local auto = CreateFrame("CheckButton", nil, host, "UICheckButtonTemplate")
  auto:SetSize(22, 22)
  auto.label = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  auto.label:SetText(L["Auto"])
  auto.label:SetPoint("RIGHT", empty, "LEFT", -10, 0)
  auto:SetPoint("RIGHT", auto.label, "LEFT", -2, 0)
  auto:SetScript("OnClick", function(self) CP.SetAutoAdd(self:GetChecked()) end)
  Tooltip(auto, L["Auto"], L["Each quest you accept is proposed for the Roadbook list (a window asks each time)."])
  xp.auto = auto

  -- Waiting animation while the Roadbook is computed (Geo.RenderBusy shows it).
  local busy = CreateFrame("Frame", nil, xp)
  busy:SetSize(400, 120)
  busy:SetPoint("TOP", xp, "TOP", 0, top - 90)
  busy:Hide()
  local busyText = busy:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  busyText:SetPoint("TOP", 0, 0)
  busyText:SetText(L["Recomputing…"])
  -- A wave running along a row of round gold lights.
  local DOTS, GAP = 5, 18
  local dots = {}
  for i = 1, DOTS do
    local d = busy:CreateTexture(nil, "ARTWORK")
    d:SetTexture("Interface\\Common\\Indicator-Yellow")
    d:SetPoint("CENTER", busyText, "BOTTOM", (i - (DOTS + 1) / 2) * GAP, -20)
    dots[i] = d
  end
  local busySub = busy:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  busySub:SetPoint("TOP", busyText, "BOTTOM", 0, -40)
  local tick = 0
  busy:SetScript("OnUpdate", function(_, elapsed)
    local t = GetTime()
    for i, d in ipairs(dots) do
      local wave = math.max(0, math.sin(t * 5 - i * 0.7)) -- 0..1, moving from left to right
      d:SetAlpha(0.25 + 0.75 * wave)
      local size = 10 + 6 * wave
      d:SetSize(size, size)
    end
    tick = tick + elapsed
    if tick < 0.5 then return end
    tick = 0
    local sec = math.floor(t - (State.computeStart or t))
    busySub:SetText(string.format(L["%d s (up to %d s) · you can keep playing meanwhile"], sec, K.PLAN_TIME))
  end)
  busy:SetScript("OnShow", function() tick = 1 end) -- elapsed time set at once
  xp.busy = busy

  function xp.UpdateMode()
    auto:SetChecked(Settings().autoAdd and true or false)
    empty:SetEnabled(not State.computing and (Geo.HasRoadbook() or #Geo.CustomRec().list > 0))
  end
  return xp
end

local function CreateMainFrame()
  State.currentTab = Settings().lastTab or State.currentTab
  if State.currentTab == "custom" then State.currentTab = "xp" end -- versions with two Roadbook tabs
  -- Same look as the Objective button: dark background, thin golden border, golden title.
  local f = Geo.CreateWindow("ForeverQuestPlannerFrame", "Forever Quest Planner", 820, 570)
  State.mainFrame = f
  f:SetPoint("CENTER")
  Geo.AddVersionFooter(f)

  local tabs = {
    { key = "xp", label = L["Roadbook"] },
    { key = "near", label = L["Around me"] },
    { key = "groups", label = L["Quest log"] },
    { key = "avail", label = L["Available"] },
  }
  -- Game tabs if the client provides the template, otherwise regular buttons.
  local tabTemplate
  for _, tpl in ipairs({ "PanelTopTabButtonTemplate", "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" }) do
    local ok, probe = pcall(CreateFrame, "Button", nil, f, tpl)
    if ok and probe then
      probe:Hide()
      tabTemplate = tpl
      break
    end
  end
  f.Tabs = {}
  local prev
  for i, t in ipairs(tabs) do
    local b
    if tabTemplate then
      b = CreateFrame("Button", "ForeverQuestPlannerFrameTab" .. i, f, tabTemplate)
      b:SetID(i)
      b:SetText(t.label)
      b.isTopTab = true
      if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 12) end
      if tabTemplate == "PanelTopTabButtonTemplate" then
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", 14, -26) end
      else
        -- "old-style" tabs, attached under the window
        if prev then b:SetPoint("LEFT", prev, "RIGHT", -14, 0) else b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 10, 2) end
      end
    else
      b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
      b:SetSize(112, 24)
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -30) end
      b:SetText(t.label)
    end
    b:SetScript("OnClick", function() SelectTab(t.key) end)
    b.tabIndex = i
    tabButtons[t.key] = b
    f.Tabs[i] = b
    prev = b
  end
  f.usesTabs = tabTemplate ~= nil
  if f.usesTabs and PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, f, #tabs) end

  -- Gear icon: opens / closes the settings (back to the previous tab).
  local gear = CreateFrame("Button", nil, f)
  gear:SetSize(18, 18)
  -- Small golden gear, vertically centered on the tab row, right after the last tab.
  gear:SetPoint("BOTTOMLEFT", f.Tabs[#f.Tabs], "BOTTOMRIGHT", 10, -1) -- sitting on the tab text line
  local gearPath = "Interface\\Buttons\\UI-OptionsButton"
  local gearTex = gear:CreateTexture(nil, "ARTWORK")
  gearTex:SetAllPoints()
  if gearTex:SetTexture(gearPath) == false then
    gearPath = "Interface\\Icons\\INV_Misc_Gear_01"
    gearTex:SetTexture(gearPath)
  end
  gear:SetScript("OnMouseDown", function() gearTex:SetVertexColor(0.7, 0.7, 0.7) end)
  gear:SetScript("OnMouseUp", function() gearTex:SetVertexColor(1, 1, 1) end)
  local glow = gear:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints()
  glow:SetTexture(gearPath)
  glow:SetBlendMode("ADD")
  glow:SetAlpha(0.5)
  gear:SetScript("OnClick", function() Geo.ToggleSettings() end)
  gear:SetScript("OnEnter", function(self)
    Geo.ShowTip(self, L["Roadbook settings"], L["Difficulty, time estimates, Roadbook and Objective options."],
      "ANCHOR_BOTTOM")
  end)
  gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- "Export" tab: selected, read-only text area.
  local eb = CreateFrame("EditBox", nil, f)
  eb:SetMultiLine(true)
  eb:SetMaxLetters(0)
  eb:SetAutoFocus(false)
  eb:SetFontObject(ChatFontNormal)
  eb:SetWidth(CONTENT_WIDTH)
  eb:SetScript("OnEscapePressed", function() f:Hide() end)
  eb:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      self:SetText(self.fullText or "")
      self:HighlightText()
    end
  end)
  eb:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  local exportPanel = CreateFrame("Frame", nil, f)
  exportPanel:SetAllPoints(f)
  local back = CreateFrame("Button", nil, exportPanel, "UIPanelButtonTemplate")
  back:SetSize(150, 22)
  back:SetPoint("TOPLEFT", 12, -70)
  back:SetText(L["< Back to the quest log"])
  back:SetScript("OnClick", function() SelectTab("groups") end)
  local hint = exportPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("LEFT", back, "RIGHT", 12, 0)
  hint:SetText(L["Text already selected: Ctrl+C to copy, Escape to close."])
  exportPanel.scroll = CreateScrollPanel(exportPanel, eb, -98)
  panels.export = exportPanel

  panels.groups = CreateFilterPanel(f, { onSearch = function(text)
    State.todoQuery = ParseQuery(text)
    Refresh()
  end })
  AddStateFilters(panels.groups, { turnin = true, inprogress = true, watched = true, pinned = true, abandon = true,
    custom = true }, journalStates)
  local exportButton = CreateFrame("Button", nil, panels.groups, "UIPanelButtonTemplate")
  exportButton:SetSize(150, 22)
  exportButton:SetPoint("TOPRIGHT", -12, -70)
  exportButton:SetText(L["Export"])
  exportButton:SetScript("OnClick", function() SelectTab("export") end)
  local questCount = panels.groups:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  questCount:SetPoint("RIGHT", exportButton, "LEFT", -12, 0)
  panels.groups.questCount = questCount

  panels.avail = CreateFilterPanel(f, { filters = {
    { key = "all", label = L["All"] },
    { key = "zone", label = L["Current zone"] },
    { key = "dungeon", label = L["Dungeons"] },
    { key = "pvp", label = L["PvP"] },
    { key = "class", label = L["Class & professions"] },
    { key = "custom", label = L["Roadbook list"] },
  }, current = function() return State.availFilter end, setCurrent = function(v)
    State.availFilter = v
    Settings().availFilter = v
  end, onSearch = function(text)
    State.availQuery = ParseQuery(text)
    Refresh()
  end, toggle = LOW_LEVEL_TOGGLE, caption = L["Quests:"] })

  panels.near = CreateFilterPanel(f, { filters = {
    { key = 200, label = "200 m" },
    { key = 500, label = "500 m" },
    { key = 1500, label = "1500 m" },
    { key = "zone", label = L["Current zone"] },
  }, current = function() return State.nearRadius end, setCurrent = function(v)
    State.nearRadius = v
    Settings().nearRadius = v
  end, onSearch = function(text)
    State.nearQuery = ParseQuery(text)
    Refresh()
  end, toggle = LOW_LEVEL_TOGGLE, caption = L["Radius:"] })
  AddStateFilters(panels.near, { turnin = true, inprogress = true, watched = true, pinned = true, available = true,
    custom = true }, nearStates)
  panels.xp = CreateRoadbookPanel(f)

  f:SetScript("OnShow", function()
    -- Same sound as opening the game's quest log.
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_OPEN) or 844) end
    for k in pairs(expandedCategories) do expandedCategories[k] = nil end
    SelectTab(State.currentTab)
  end)
  f:SetScript("OnHide", function()
    StopNearTicker()
    Geo.HideRowTooltip()
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_CLOSE) or 845) end
  end)
end

local function ToggleMainFrame(tab)
  if not State.mainFrame then CreateMainFrame() end
  if tab then State.currentTab = tab end
  if State.mainFrame:IsShown() then
    if tab then SelectTab(State.currentTab) else State.mainFrame:Hide() end
  else
    State.mainFrame:Show() -- OnShow selects the current tab
  end
end
CP.OpenWindow = ToggleMainFrame

---------------------------------------------------------------------------
-- Export to file: capture + UI reload
---------------------------------------------------------------------------
local function ExportAndSave()
  if InCombatLockdown() then
    Print(L["Not possible in combat, try again once out of combat."])
    return
  end
  local count = Snapshot()
  Print(string.format(L["%d quests exported, reloading the UI to write the file…"], count))
  ReloadUI()
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------

local function UpdateButtonPosition()
  local angle = math.rad(Settings().minimapAngle or 200)
  local radius = (Minimap:GetWidth() / 2) + 10
  State.minimapButton:ClearAllPoints()
  State.minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnDragUpdate()
  local mx, my = Minimap:GetCenter()
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  cx, cy = cx / scale, cy / scale
  Settings().minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
  UpdateButtonPosition()
end

local function CreateMinimapButton()
  if State.minimapButton or not Minimap then return end

  local b = CreateFrame("Button", "ForeverQuestPlannerMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("CENTER", 0, 1)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      Geo.ToggleSettings()
    elseif State.mainFrame and State.mainFrame:IsShown() then
      State.mainFrame:Hide()
    else
      ToggleMainFrame("xp") -- always opens on the Roadbook's tab
    end
  end)
  b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddDoubleLine("Forever Quest Planner", "v" .. Geo.Version(), 1, 0.82, 0, 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L["|cffffff00Click|r: Roadbook / close the window"], 1, 1, 1)
    GameTooltip:AddLine(L["|cffffff00Right-click|r: settings"], 1, 1, 1)
    GameTooltip:AddLine(L["|cffffff00Drag|r: move the icon"], 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  State.minimapButton = b
  UpdateButtonPosition()
  if Settings().hideMinimap then b:Hide() end
end

-- Shared with the next files.
ns.CreateMinimapButton, ns.ExportAndSave, ns.ToggleMainFrame = CreateMinimapButton, ExportAndSave, ToggleMainFrame
