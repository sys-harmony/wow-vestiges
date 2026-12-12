-- Vestiges - MapPins: discovered vestiges and deaths on the world map

local ADDON, ns = ...
local L = ns.L
local GOLD, SEED_TINT, classColor = ns.Style.GOLD, ns.Style.SEED_TINT, ns.Style.classColor -- UI.lua

-- World map pins
-------------------------------------------------------------------------------
local PIN_TEMPLATE = "VestigesMapPinTemplate"

VestigesMapPinMixin = CreateFromMixins(MapCanvasPinMixin)

function VestigesMapPinMixin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
    self:SetScalingLimits(1, 1.0, 1.25)
end

function VestigesMapPinMixin:OnAcquired(e)
    self.entry = e
    self:SetPosition(e.x / 10000, e.y / 10000)
    if e.kind == "death" then
        self:SetSize(12, 12)
        self.Icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        self.Icon:SetTexCoord(0, 1, 0, 1)
        self.Icon:SetVertexColor(classColor(e.class))
        self.Icon:SetAlpha(0.75)
    else
        local s = e.score or 0
        self:SetSize(s >= ns.GOOD_SCORE and 20 or 16, s >= ns.GOOD_SCORE and 20 or 16)
        self.Icon:SetTexture("Interface\\Icons\\INV_Misc_Rune_01")
        self.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local sealed = not ns.IsDiscovered(e)
        self.Icon:SetDesaturated(sealed)
        if sealed then
            self:SetSize(14, 14)
            self.Icon:SetVertexColor(0.8, 0.8, 0.8)
        elseif e.seed then
            self.Icon:SetVertexColor(SEED_TINT[1], SEED_TINT[2], SEED_TINT[3])
        else
            self.Icon:SetVertexColor(1, 1, 1)
        end
        self.Icon:SetAlpha(sealed and 0.7 or 1)
        if not sealed and ns.IsHidden(e) then   -- hidden by you: greyed out, right-click to show again
            self.Icon:SetDesaturated(true)
            self.Icon:SetVertexColor(0.7, 0.7, 0.7)
            self.Icon:SetAlpha(0.45)
        end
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
ns.Listen("DATA_CHANGED", refreshMap)
ns.Listen("SETTINGS_CHANGED", refreshMap)
