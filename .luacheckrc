-- luacheck (run by tools/check.sh): the game is Lua 5.1; the addon reads and writes no global outside this
-- list (a real new WoW API: add it here; a name from another file is imported from ns).
std = "lua51"
cache = false -- the sources are mounted read-only (tools/test.sh)
exclude_files = { "tools/cases" } -- captured data, not written by hand
files["tests/**/*_spec.lua"] = { std = "+busted" }

-- written by the addon (the other ones are only read)
globals = {
  "ForeverQuestPlannerBackup", "ForeverQuestPlannerBench", "ForeverQuestPlannerDB", "ForeverQuestPlannerSettings",
  "SLASH_FOREVERQUESTPLANNER1", "SlashCmdList", "StaticPopupDialogs",
}
read_globals = {
  "AddQuestWatch", "BackdropTemplateMixin", "CANCEL", "CLOSE", "C_AddOns", "C_Container", "C_Item", "C_Map",
  "C_QuestLog", "C_Reputation", "C_SkillInfo", "C_Spell", "C_TaxiMap", "C_Texture", "C_Timer", "ChatEdit_InsertLink",
  "ChatFontNormal", "ChatFrame_OpenChat", "CreateFrame", "CreateVector2D", "DEFAULT_CHAT_FRAME", "Enum", "GameTooltip",
  "GetAddOnMetadata", "GetBindLocation", "GetCoinTextureString", "GetCursorPosition", "GetFactionInfoByID",
  "GetInventoryItemLink", "GetItemCooldown", "GetItemCount", "GetItemInfo", "GetLocale", "GetMaxPlayerLevel",
  "GetNormalizedRealmName", "GetNumGroupMembers", "GetNumQuestLogChoices", "GetNumQuestLogRewards", "GetPlayerFacing",
  "GetProfessionInfo", "GetProfessions", "GetQuestDifficultyColor", "GetQuestGreenRange", "GetQuestLink",
  "GetQuestLogChoiceInfo", "GetQuestLogItemLink", "GetQuestLogQuestText", "GetQuestLogRewardInfo",
  "GetQuestLogRewardMoney", "GetQuestLogRewardXP", "GetQuestLogSelection", "GetQuestLogTitle", "GetQuestUiMapID",
  "GetRealZoneText", "GetRealmName", "GetSpellCooldown", "GetSpellInfo", "GetSpellTexture", "GetSubZoneText",
  "GetTime", "GetUnitSpeed", "GetXPExhaustion", "GetZoneText", "InCombatLockdown", "IsInInstance", "IsMounted",
  "issecretvalue",
  "IsPlayerSpell", "IsResting", "IsQuestWatched", "IsShiftKeyDown", "IsSpellKnown", "MenuUtil", "Minimap", "OKAY",
  "PanelTemplates_SetNumTabs", "PanelTemplates_SetTab", "PanelTemplates_TabResize", "PlaySound",
  "QuestMapFrame_OpenToQuestDetails", "QuestMapFrame_ShowQuestDetails", "QuestieLoader", "ReloadUI",
  "RemoveQuestWatch", "SOUNDKIT", "ShowUIPanel", "StaticPopup_Show", "TakeTaxiNode", "TaxiNodeName", "ToggleWorldMap",
  "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitClass", "UnitFactionGroup", "UnitFullName", "UnitGUID",
  "UnitIsDead", "UnitIsDeadOrGhost", "UnitLevel", "UnitName", "UnitOnTaxi", "UnitQuestTrivialLevelRange", "UnitRace",
  "UnitXP", "UnitXPMax", "WorldMapFrame", "YES", "date", "debugprofilestop", "debugstack", "hooksecurefunc",
  "strsplit", "time", "tinsert", "wipe",
}
