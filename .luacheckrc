-- luacheck configuration (https://luacheck.readthedocs.io).
-- WoW: Forever runs Lua 5.1 (in game: /run print(_VERSION)).
std = "lua51"
max_line_length = false
-- Event handlers and callbacks receive arguments they do not always need.
unused_args = false

include_files = { "Vestiges/**/*.lua", "Vestiges_Atelier/**/*.lua" }

ignore = {
    "211/ADDON", -- local ADDON, ns = ...: not every file needs the addon name
    "542",       -- empty if branches, kept on purpose to document a case
}

-- Globals the addon defines: saved variables, slash commands, key bindings,
-- XML mixins and functions named in the TOC.
globals = {
    "SLASH_VESTIGES1", "SLASH_VESTIGES2", "SLASH_VESTIGESATELIER1", "SlashCmdList",
    "StaticPopupDialogs", "Vestiges_OnCompartmentClick", "Vestiges_OnCompartmentEnter",
    "Vestiges_OnCompartmentLeave", "VestigesAPI", "VestigesAtelier_BuildCorrections",
    "VestigesAtelier_BuildExport", "VestigesAtelierDB", "VestigesDB", "VestigesMapPinMixin",
}

-- The WoW API the addon reads. A name missing here is either new API to add,
-- or a typo.
read_globals = {
    "C_ChatInfo", "C_ClassColor", "C_Map", "C_SuperTrack", "C_Timer", "C_XMLUtil", "ChatFontNormal",
    "ChatFrame_RemoveChannel", "ChatFrameUtil", "CreateFrame", "CreateFromMixins", "GameTooltip",
    "GetChannelName", "GetCursorPosition", "geterrorhandler", "GetLocale", "GetNormalizedRealmName", "GetPlayerFacing",
    "GetServerTime", "GetTime", "InCombatLockdown", "IsInInstance", "issecretvalue", "IsShiftKeyDown",
    "IsTrialAccount", "IsVeteranTrialAccount", "JoinTemporaryChannel", "MapCanvasDataProviderMixin",
    "MapCanvasPinMixin", "MenuUtil", "Minimap", "NO", "NUM_CHAT_WINDOWS", "PlaySound",
    "RAID_CLASS_COLORS", "SOUNDKIT", "StaticPopup_Show", "time", "tinsert", "UIErrorsFrame",
    "UiMapPoint", "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitClass", "UnitFullName",
    "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPosition", "wipe", "WorldMapFrame", "YES",
}
