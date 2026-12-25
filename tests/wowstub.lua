-- Minimal World of Warcraft API stub for offline testing (Lua 5.1)
SIM = { now = 1000, server = 1780000000, timers = {}, outbox = {}, frames = {}, prints = {},
        pos = { y = -8900, x = 600, inst = 0, map = 1429, mx = 0.42, my = 0.65 },
        inInstance = false, combat = false, trial = false, joined = false,
        name = "Alice", realm = "Ysondre", locale = "frFR", modernDropdown = false }

local function noop() end
local mockMT
local function newMock()
    local m = { __scripts = {} }
    return setmetatable(m, mockMT)
end
mockMT = {
    __index = function(t, k)
        if k == "SetScript" then
            return function(self, name, fn) self.__scripts[name] = fn end
        elseif k == "GetScript" then
            return function(self, name) return self.__scripts[name] end
        elseif k == "RegisterEvent" then
            return function(self) SIM.frames[self] = true end
        elseif k == "SetupMenu" then
            return function(self, fn) fn(self, newMock()) end
        elseif k == "SetRotation" then
            return function(self, r) rawset(self, "__rot", r) end
        elseif k == "GetStringHeight" then
            return function() return 20 end
        elseif k == "Show" then
            return function(self) rawset(self, "__shown", true) end
        elseif k == "Hide" then
            return function(self) rawset(self, "__shown", false) end
        elseif k == "LockHighlight" then
            return function(self) rawset(self, "__lit", true) end
        elseif k == "UnlockHighlight" then
            return function(self) rawset(self, "__lit", false) end
        elseif k == "IsLit" then
            return function(self) return rawget(self, "__lit") == true end
        elseif k == "SetEnabled" then
            return function(self, on) rawset(self, "__enabled", on and true or false) end
        elseif k == "IsEnabled" then
            return function(self) local v = rawget(self, "__enabled"); if v == nil then return true end return v end
        elseif k == "SetText" then
            return function(self, t) rawset(self, "__text", t) end
        elseif k == "GetText" then
            return function(self) return rawget(self, "__text") end
        elseif k == "SetShown" then
            return function(self, on) rawset(self, "__shown", on and true or false) end
        elseif k == "IsShown" then
            return function(self) return rawget(self, "__shown") or false end
        elseif k:sub(1, 6) == "Create" or k == "AcquirePin" then
            return function() return newMock() end
        elseif k:sub(1, 2) == "Is" then
            return function() return false end
        end
        return noop
    end,
}

function CreateFrame(_, name) local f = newMock(); if name then _G[name] = f end return f end
UIParent, GameTooltip, WorldMapFrame, UIErrorsFrame = newMock(), newMock(), newMock(), newMock()
UISpecialFrames = {}
Minimap = newMock()
rawset(Minimap, "GetWidth", function() return 140 end)
rawset(Minimap, "GetCenter", function() return 1000, 600 end)
rawset(Minimap, "GetEffectiveScale", function() return 1 end)
SIM.cursor = { 1000, 700 }
function GetCursorPosition() return SIM.cursor[1], SIM.cursor[2] end
tinsert, tremove = table.insert, table.remove
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateFromMixins(...)
    local o = {}
    for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do o[k] = v end end
    return o
end
MapCanvasDataProviderMixin = { GetMap = function() return SIM.map or newMock() end }
-- As in Blizzard_MapCanvas: the map calls CheckMouseButtonPassthrough on every pin it places.
MapCanvasPinMixin = {
    ShouldMouseButtonBePassthrough = function(_, button) return button == "RightButton" end,
    CheckMouseButtonPassthrough = function(self, ...)
        self:SetPassThroughButtons()
        local through = {}
        for i = 1, select("#", ...) do
            local button = select(i, ...)
            if self:ShouldMouseButtonBePassthrough(button) then table.insert(through, button) end
        end
        self:SetPassThroughButtons(unpack(through))
    end,
}
SOUNDKIT = {}
PlaySound = noop
SlashCmdList = {}
SIM.errors = {}   -- what reached the game's error handler
function geterrorhandler() return function(err) table.insert(SIM.errors, tostring(err)) end end
NUM_CHAT_WINDOWS = 1
RAID_CLASS_COLORS = {}

function GetLocale() return SIM.locale end
function GetTime() return SIM.now end
function GetServerTime() return SIM.server + math.floor(SIM.now) end
-- WoW Forever: the surname comes as the second value; without one, the realm.
function UnitName() return SIM.name, SIM.surname end
function UnitFullName() return SIM.name, SIM.surname or SIM.realm end
function GetNormalizedRealmName() return SIM.realm end
function IsInInstance() return SIM.inInstance end
function InCombatLockdown() return SIM.combat end
function UnitAffectingCombat() return SIM.combat end
function UnitOnTaxi() return SIM.taxi or false end
function IsTrialAccount() return SIM.trial end
function IsShiftKeyDown() return false end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 23 end
SIM.facing = 0
function GetPlayerFacing() return SIM.facing end
-- Secret values. In combat the game hides part of what it hands addons: a
-- secret can be passed along or tested with issecretvalue, and nothing else
-- (comparing it, adding to it, indexing or joining it errors). SIM.Secret(v)
-- makes one. Tables that come with an event are secret field by field in
-- combat, all together: SIM.Fire fails when the addon read fields of such a
-- table without asking issecretvalue about any of them, since testing one
-- directly errors in the game (an "if" on a secret is the one misuse only the
-- game itself can see).
local secretMT, checked = {}, setmetatable({}, { __mode = "k" })
local function misuse(op) return function() error("SECRET MISUSE: " .. op, 2) end end
for _, op in ipairs({ "index", "newindex", "call", "concat", "add", "sub", "mul", "div", "mod", "pow", "unm", "lt", "le", "eq" }) do
    secretMT["__" .. op] = misuse(op)
end
secretMT.__tostring = function() return "<secret>" end
function SIM.Secret(v)
    local s = setmetatable({}, secretMT)
    rawset(s, "\0v", v)
    return s
end
function issecretvalue(v)
    local secret = type(v) == "table" and getmetatable(v) == secretMT
    if secret then checked[v] = true end
    return secret
end
local function secretFields(t, reads)
    return setmetatable({}, {
        __index = function(_, k)
            if t[k] == nil then return nil end
            local s = SIM.Secret(t[k])
            table.insert(reads, { k, s })
            return s
        end,
        __newindex = misuse("newindex"),
    })
end
function UnitPosition()
    if SIM.inInstance then return nil end
    return SIM.pos.y, SIM.pos.x, 0, SIM.pos.inst
end
function print(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    table.insert(SIM.prints, table.concat(t, " ")) end

SIM.waypoint = nil
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = noop }
C_Map = {
    GetMapInfo = function(id) return { name = "Zone" .. id } end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(p) SIM.waypoint = p end,
    GetBestMapForUnit = function() return SIM.pos.map end,
    -- Geometrically coherent with the world: 5000 x 4000 yd map, x grows EAST, y grows SOUTH.
    -- World axes: pos.x = north, pos.y = west (UnitPosition's first return).
    GetMapWorldSize = function() return 5000, 4000 end,
    GetPlayerMapPosition = function()
        local mx = 0.42 - (SIM.pos.y + 8900) / 5000
        local my = 0.65 - (SIM.pos.x - 600) / 4000
        return { GetXY = function() return mx, my end }
    end,
}
C_ChatInfo = {
    RegisterAddonMessagePrefix = noop,
    InChatMessagingLockdown = function() return false end,
    SendAddonMessage = function(prefix, msg, chan, target)
        assert(#msg <= 255, "message too long: " .. #msg)
        table.insert(SIM.outbox, msg)
    end,
}
C_ClassColor = nil
C_XMLUtil = { GetTemplateInfo = function() return SIM.modernDropdown and {} or nil end }
function JoinTemporaryChannel() SIM.joined = true end
function GetChannelName() return SIM.joined and 5 or 0 end

C_Timer = {}
function C_Timer.After(d, fn) table.insert(SIM.timers, { at = SIM.now + d, fn = fn }) end
function C_Timer.NewTicker(d, fn)
    local t = { at = SIM.now + d, fn = fn, every = d }
    table.insert(SIM.timers, t)
    return t
end

function SIM.Advance(sec)
    local target = SIM.now + sec
    while true do
        local best, bi
        for i, t in ipairs(SIM.timers) do
            if t.at <= target and (not best or t.at < best.at) then best, bi = t, i end
        end
        if not best then break end
        SIM.now = best.at
        if best.every then best.at = best.at + best.every else table.remove(SIM.timers, bi) end
        best.fn()
    end
    SIM.now = target
end

function SIM.Fire(event, ...)
    local n, args, reads = select("#", ...), { ... }, {}
    if SIM.combat then
        for i = 1, n do
            if type(args[i]) == "table" and not issecretvalue(args[i]) then
                reads[i] = {}
                args[i] = secretFields(args[i], reads[i])
            end
        end
    end
    for f in pairs(SIM.frames) do
        local h = f.__scripts.OnEvent
        if h then h(f, event, unpack(args, 1, n)) end
    end
    for _, list in pairs(reads) do
        local fields, asked = {}, false
        for _, r in ipairs(list) do
            fields[#fields + 1] = tostring(r[1])
            asked = asked or checked[r[2]] == true
        end
        if #fields > 0 and not asked then
            error(("SECRET MISUSE: %s: field %s read in combat without issecretvalue"):format(event, table.concat(fields, ", ")), 2)
        end
    end
end

function SIM.TakeOutbox()
    local o = SIM.outbox
    SIM.outbox = {}
    return o
end
