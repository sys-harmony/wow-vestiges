-- Vestiges - Minimap: the minimap button
-- Left-click: engrave (same as /vg). Right-click or Shift-click: stats.
-- Drag it around the minimap; /vg minimap hides or shows it.
-- Hand-made (no LibDBIcon) so the addon stays dependency-free, with the same
-- geometry as LibDBIcon so it lines up with every other minimap button.

local ADDON, ns = ...
local L = ns.L

local ICON = "Interface\\AddOns\\Vestiges\\Media\\minimap"   -- the rune in a round seal, drawn for this button
local PAD = 5             -- distance outside the minimap edge (same as LibDBIcon)
local DEFAULT_ANGLE = 220 -- degrees, bottom-left of the minimap

local button

local function place()
    local angle = math.rad(ns.db.settings.minimapAngle or DEFAULT_ANGLE)
    local r = (Minimap:GetWidth() or 140) / 2 + PAD
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    if not (mx and cx) then return end
    local scale = Minimap:GetEffectiveScale() or 1
    cx, cy = cx / scale, cy / scale
    ns.db.settings.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
    place()
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Vestiges")
    GameTooltip:AddLine(L.DISCOVERED_COUNT:format(ns.DiscoveredCount and ns.DiscoveredCount() or 0), 1, 0.82, 0)
    GameTooltip:AddLine(L.MINIMAP_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end

local function create()
    local b = CreateFrame("Button", "VestigesMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER", 0, 1)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" or IsShiftKeyDown() then ns.PrintStats() else ns.OpenComposer() end
    end)
    b:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)
    b:SetScript("OnEnter", showTooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function refresh()
    if not button then return end
    if ns.db.settings.minimap then place(); button:Show() else button:Hide() end
end

ns.Listen("DB_READY", function()
    if not Minimap then return end
    button = button or create()
    ns.minimapButton = button
    refresh()
end)

ns.Listen("SETTINGS_CHANGED", function(key)
    if key == "minimap" then refresh() end
end)
