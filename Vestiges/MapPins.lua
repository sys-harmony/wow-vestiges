-- Vestiges - MapPins: discovered vestiges and deaths on the world map

local ADDON, ns = ...
local L = ns.L
local GOLD, SEED_TINT = ns.Style.GOLD, ns.Style.SEED_TINT -- UI.lua
local classColor, steleColor = ns.Style.classColor, ns.Style.steleColor

-- World map pins
-------------------------------------------------------------------------------
local PIN_TEMPLATE = "VestigesMapPinTemplate"
local STELE = "Interface\\AddOns\\" .. ADDON .. "\\Media\\stele-32.tga"   -- drawn for this size

VestigesMapPinMixin = CreateFromMixins(MapCanvasPinMixin)

function VestigesMapPinMixin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
    self:SetScalingLimits(1, 1.0, 1.25)
    self.Halo:SetVertexColor(1, 0.86, 0.45, 0.9)
end

-- The map hands the same pins back for other entries: every property is set for every kind.
function VestigesMapPinMixin:OnAcquired(e)
    self.entry = e
    self:SetPosition(e.x / 10000, e.y / 10000)
    local size, alpha, halo = 18, 1, false
    if e.kind == "death" then
        size, alpha = 12, 0.75
        self.Icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        self.Icon:SetVertexColor(classColor(e.class))
    else
        self.Icon:SetTexture(STELE)
        if not ns.IsDiscovered(e) then
            size, alpha = 16, 0.75
            self.Icon:SetVertexColor(0.75, 0.75, 0.75)
        elseif ns.IsHidden(e) then   -- hidden by you: faded, right-click to show again
            alpha = 0.45
            self.Icon:SetVertexColor(0.7, 0.7, 0.7)
        else
            if (e.score or 0) >= ns.GOOD_SCORE then size, halo = 22, true end
            self.Icon:SetVertexColor(steleColor(e))
        end
    end
    self:SetSize(size, size)
    self.Icon:SetAlpha(alpha)
    self.Halo:SetShown(halo)
end

-- A right click goes through a pin to the map, which zooms out, except on a vestige you hid:
-- there it shows it again (OnMouseUp).
function VestigesMapPinMixin:ShouldMouseButtonBePassthrough(button)
    local e = self.entry
    return button == "RightButton" and not (e.kind == "msg" and ns.IsHidden(e))
end

-- The map calls this for every pin it places, and the game refuses it to addons in combat:
-- pins placed during a fight are placed again when it ends.
local placedInCombat = false
function VestigesMapPinMixin:CheckMouseButtonPassthrough(...)
    if InCombatLockdown() then
        placedInCombat = true
    else
        MapCanvasPinMixin.CheckMouseButtonPassthrough(self, ...)
    end
end

function VestigesMapPinMixin:OnMouseUp(button)
    local e = self.entry
    if button == "RightButton" and e and e.kind == "msg" and ns.IsHidden(e) then
        if e.seed and ns.db.seedVotes[e.id] == -1 then ns.db.seedVotes[e.id] = nil end
        if ns.UnhideVestige(e.id) then
            ns.Print(L.UNHIDDEN, ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?")
            GameTooltip:Hide()
        end
    end
end

function VestigesMapPinMixin:OnMouseEnter()
    local e = self.entry
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if e.kind == "death" then
        GameTooltip:SetText(L.DEATH_TIP:format(ns.ShortName(e.author), e.lvl), classColor(e.class))
        GameTooltip:AddLine(ns.Ago(e.ts), 0.7, 0.7, 0.7)
    elseif not ns.IsDiscovered(e) then
        GameTooltip:SetText(L.UNDISCOVERED, 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L.UNDISCOVERED_HINT, 0.7, 0.7, 0.7)
    else
        GameTooltip:SetText(ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?", 1, 0.95, 0.82, 1, true)
        if e.seed then
            GameTooltip:AddLine(L.BY_SEED, SEED_TINT[1], SEED_TINT[2], SEED_TINT[3])
        else
            GameTooltip:AddLine(L.BY:format(ns.ShortName(e.author), ns.Ago(e.ts)), 0.7, 0.7, 0.7)
            GameTooltip:AddLine(L.SCORE:format(e.score or 0), GOLD[1], GOLD[2], GOLD[3])
        end
        if ns.IsHidden(e) then GameTooltip:AddLine(L.HIDDEN_MAP, 0.6, 0.6, 0.6) end
    end
    GameTooltip:Show()
end

function VestigesMapPinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

local Provider = CreateFromMixins(MapCanvasDataProviderMixin)

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(PIN_TEMPLATE)
end

function Provider:RefreshAllData()
    self:RemoveAllData()
    if not ns.db then return end
    local mapID = self:GetMap():GetMapID()
    local showDeaths = ns.db.settings.deaths
    for _, e in pairs(ns.byMap[mapID] or {}) do
        if ns.ShownOnMap(e, showDeaths) then
            self:GetMap():AcquirePin(PIN_TEMPLATE, e)
        end
    end
end

function Provider:OnMapChanged()
    self:RefreshAllData()
end

ns.On("PLAYER_LOGIN", function()
    if WorldMapFrame and WorldMapFrame.AddDataProvider then
        WorldMapFrame:AddDataProvider(Provider)
    end
end)

local refreshPending
local function refreshMap()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0.5, function()
        refreshPending = false
        if WorldMapFrame and WorldMapFrame:IsShown() and Provider:GetMap() then Provider:RefreshAllData() end
    end)
end
ns.On("PLAYER_REGEN_ENABLED", function()
    if placedInCombat then
        placedInCombat = false
        refreshMap()
    end
end)
ns.Listen("DATA_CHANGED", refreshMap)
ns.Listen("SETTINGS_CHANGED", refreshMap)
