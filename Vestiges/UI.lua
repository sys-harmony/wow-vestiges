-- Vestiges - UI: the shared look, the discovery popup, the compass, the mass grave warning

local ADDON, ns = ...
local L = ns.L

local FANCY_FONT = "Fonts\\MORPHEUS.ttf"
local GOLD = { 0.85, 0.71, 0.42 }
local SEED_TINT = { 0.62, 0.86, 1 }   -- the Keeper's vestiges glow pale blue
local STELE_GOLD = { 0.96, 0.84, 0.55 }   -- everyone else's

-- The stele textures are white on black: this gives them their color.
local function steleColor(e)
    local c = e.seed and SEED_TINT or STELE_GOLD
    return c[1], c[2], c[3]
end

local function classColor(class)
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    return c and c.r or 1, c and c.g or 1, c and c.b or 1
end

local function safeSound(kit, fallback)
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT[kit]) or fallback)
end

local BACKDROP = {
    bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
    tile = true, tileSize = 32, edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}

local function addFade(frame, duration)
    local ag = frame:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(duration or 0.35); a:SetSmoothing("OUT")
    ag:SetScript("OnPlay", function() frame:SetAlpha(0) end)
    ag:SetScript("OnFinished", function() frame:SetAlpha(1) end)
    return ag
end

-------------------------------------------------------------------------------
-- Discovery popup
-------------------------------------------------------------------------------
local Reader = CreateFrame("Frame", "VestigesReader", UIParent, "BackdropTemplate")
Reader:SetSize(480, 150)
Reader:SetPoint("TOP", 0, -150)
Reader:SetBackdrop(BACKDROP)
Reader:SetFrameStrata("HIGH")
Reader:SetClampedToScreen(true)
Reader:SetMovable(true)
Reader:EnableMouse(true)
Reader:RegisterForDrag("LeftButton")
Reader:SetScript("OnDragStart", Reader.StartMoving)
Reader:SetScript("OnDragStop", Reader.StopMovingOrSizing)
Reader:Hide()

Reader.rune = Reader:CreateTexture(nil, "ARTWORK")
Reader.rune:SetSize(36, 36)
Reader.rune:SetPoint("TOPLEFT", 16, -16)
Reader.rune:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\stele-64.tga")

Reader.title = Reader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
Reader.title:SetPoint("TOPLEFT", Reader.rune, "TOPRIGHT", 10, -2)
Reader.title:SetText(L.ENGRAVED_HERE:upper())

Reader.count = Reader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
Reader.count:SetPoint("TOPRIGHT", -34, -18)

Reader.phrase = Reader:CreateFontString(nil, "OVERLAY")
Reader.phrase:SetFont(FANCY_FONT, 20, "")
Reader.phrase:SetTextColor(1, 0.95, 0.82)
Reader.phrase:SetShadowOffset(1, -1)
Reader.phrase:SetPoint("TOPLEFT", Reader.rune, "BOTTOMLEFT", 0, -8)
Reader.phrase:SetPoint("RIGHT", -18, 0)
Reader.phrase:SetJustifyH("LEFT")
Reader.phrase:SetWordWrap(true)

Reader.meta = Reader:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
Reader.meta:SetPoint("BOTTOMLEFT", 18, 37)

Reader.score = Reader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
Reader.score:SetPoint("TOPLEFT", Reader.title, "BOTTOMLEFT", 0, -3)

local function makeButton(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 100, 22)
    b:SetText(text)
    return b
end

-- The look shared with Composer.lua and MapPins.lua.
ns.Style = { FANCY_FONT = FANCY_FONT, GOLD = GOLD, SEED_TINT = SEED_TINT, classColor = classColor,
    steleColor = steleColor, makeButton = makeButton }

Reader.down = makeButton(Reader, L.DISPARAGE, 96)
Reader.down:SetPoint("BOTTOMRIGHT", -16, 14)
Reader.up = makeButton(Reader, L.APPRAISE, 96)
Reader.up:SetPoint("RIGHT", Reader.down, "LEFT", -6, 0)

Reader.close = CreateFrame("Button", nil, Reader, "UIPanelCloseButton")
Reader.close:SetPoint("TOPRIGHT", -2, -2)

-- "Never show this vestige again": a quiet grey text link under the vote buttons,
-- the usual place for a secondary action, so it is never taken for a vote.
local demoVote             -- /vg demo: the vote shown, never saved
local hiddenNow = false   -- the popup's vestige was just hidden (link reads "click to undo")
-- "Don't show this vestige again": a quiet grey link on the left, in line with
-- the vote buttons, under the author line. Nothing sits under the buttons.
-- The text is a plain FontString built exactly like the author line and pinned
-- to it (same font, same x); an invisible button on top takes the clicks.
Reader.hideText = Reader:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
Reader.hideText:SetPoint("TOPLEFT", Reader.meta, "BOTTOMLEFT", 0, -8)
Reader.hideText:SetJustifyH("LEFT")
Reader.hideText:SetWordWrap(false)
Reader.hideBtn = CreateFrame("Button", nil, Reader)
Reader.hideBtn:SetPoint("TOPLEFT", Reader.hideText, "TOPLEFT", -2, 3)
Reader.hideBtn:SetPoint("BOTTOMRIGHT", Reader.hideText, "BOTTOMRIGHT", 2, -3)
Reader.hideBtn:SetScript("OnEnter", function() Reader.hideText:SetFontObject("GameFontHighlightSmall") end)
Reader.hideBtn:SetScript("OnLeave", function() Reader.hideText:SetFontObject("GameFontDisableSmall") end)
local LINK_MAX = 236   -- never reaches the Appraise button

Reader.fade = addFade(Reader, 0.5)

function Reader:Refresh()
    local e = self.entry
    if not e then return end
    self.score:SetText(e.seed and "" or L.SCORE:format(e.score or 0))
    local mine = e.author == ns.Me()
    local vote = e.demo and demoVote or ns.MyVote(e.id)
    -- Both buttons stay red and clickable (you can change your mind); the one you
    -- chose keeps its glow lit, the way Blizzard marks a selected button.
    self.up:SetEnabled(not mine)
    self.down:SetEnabled(not mine)
    if vote == 1 and not mine then self.up:LockHighlight() else self.up:UnlockHighlight() end
    if vote == -1 and not mine then self.down:LockHighlight() else self.down:UnlockHighlight() end
end

-- The grey link toggles in place: "Don't show this vestige again" <-> "Vestige
-- hidden · Undo". Nothing else in the popup moves.
function Reader:SetHiddenState(on)
    hiddenNow = on and true or false
    local t = self.hideText
    t:SetWidth(0)
    t:SetText(on and L.HIDDEN_UNDO or L.HIDE_LINK)
    t:SetWidth(math.min((t:GetStringWidth() or 0) + 2, LINK_MAX))
    if on then self.hideAt = GetTime() + 8 end
end
ns.ReaderHiddenNow = function() return hiddenNow end

function Reader:ShowEntry(e, first)
    if self.entry ~= e then demoVote = nil end   -- a demo starts with no vote
    self.entry = e
    self:SetHiddenState(false)
    if first then
        self.title:SetText(L.NEW_VESTIGE:upper())
        self.title:SetTextColor(1, 0.82, 0.2)
        self.count:SetText(L.DISCOVERED_COUNT:format(ns.DiscoveredCount()))
    else
        self.title:SetText(L.ENGRAVED_HERE:upper())
        self.title:SetTextColor(1, 0.82, 0)
        self.count:SetText("")
    end
    self.phrase:SetText(ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?")
    if e.seed then
        self.meta:SetText(L.BY_SEED)
    else
        self.meta:SetText(L.BY:format(ns.ShortName(e.author), ns.Ago(e.ts)))
    end
    self.rune:SetVertexColor(steleColor(e))
    local h = 120 + self.phrase:GetStringHeight()
    self:SetHeight(math.max(148, h))
    self:Refresh()
    self:Show()
    self.fade:Play()
    if first then
        safeSound("UI_LEGENDARY_LOOT_TOAST", 63971)
    else
        safeSound("UI_70_ARTIFACT_FORGE_RELIC_PLACE", 54126)
    end
    self.hideAt = GetTime() + 14
end

Reader:SetScript("OnUpdate", function(self)
    if self.hideAt and GetTime() > self.hideAt and not self:IsMouseOver() then
        self.hideAt = nil
        self:Hide()
    end
end)
Reader.up:SetScript("OnClick", function()
    local e = Reader.entry
    if e.demo then   -- demo: same look as a real vote, nothing saved
        demoVote = 1
        if e.seed and hiddenNow then Reader:SetHiddenState(false) end
        Reader:Refresh()
        return
    end
    ns.Vote(e.id, 1)
    if e.seed then Reader:SetHiddenState(ns.IsHidden(e)) end   -- appraising a Keeper vestige shows it again
    Reader:Refresh()
end)
Reader.down:SetScript("OnClick", function()
    local e = Reader.entry
    if e.demo then   -- demo: same look as a real vote, nothing saved
        demoVote = -1
        if e.seed then Reader:SetHiddenState(true) end
        Reader:Refresh()
        return
    end
    ns.Vote(e.id, -1)
    -- A Keeper vestige disparaged is hidden for you: the link says so, click to undo.
    if e.seed then Reader:SetHiddenState(ns.IsHidden(e)) end
    Reader:Refresh()
end)
Reader.hideBtn:SetScript("OnClick", function()
    GameTooltip:Hide()
    local e = Reader.entry
    if not e then return end
    if hiddenNow then   -- undo
        if not e.demo then
            ns.UnhideVestige(e.id)
            if e.seed and ns.db.seedVotes[e.id] == -1 then ns.db.seedVotes[e.id] = nil end
        end
        Reader:SetHiddenState(false)
        Reader.hideAt = GetTime() + 14
    elseif e.demo or ns.HideVestige(e.id) then
        Reader:SetHiddenState(true)
    end
    Reader:Refresh()
end)

ns.Listen("READ", function(e, first) Reader:ShowEntry(e, first) end)

ns.Listen("SENSED", function()
    if UIErrorsFrame then UIErrorsFrame:AddMessage(L.SENSED, GOLD[1], GOLD[2], GOLD[3]) end
    safeSound("MAP_PING", 3175)
end)
ns.Listen("DATA_CHANGED", function() if Reader:IsShown() then Reader:Refresh() end end)

-------------------------------------------------------------------------------
-- Compass: a small golden arrow and the distance to the nearest undiscovered
-- vestige. It hides under 15 yd: the last yards are found by eye. SHOW_ARROW = false
-- would leave the distance alone (tried in 1.5.1: too hard to find).
-------------------------------------------------------------------------------
local SHOW_ARROW = true
local Compass = CreateFrame("Frame", "VestigesCompass", UIParent)
Compass:SetSize(170, 34)
-- Below the mirror timers (breath, fatigue, feign death), which stack from
-- about 96 px under the top of the screen.
Compass:SetPoint("TOP", 0, -175)
Compass:Hide()

Compass.arrow = Compass:CreateTexture(nil, "ARTWORK")
Compass.arrow:SetSize(32, 32)
Compass.arrow:SetPoint("LEFT")
-- Our own artwork, drawn pointing straight up: rotation 0 = ahead.
Compass.arrow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\arrow.tga")

Compass.text = Compass:CreateFontString(nil, "OVERLAY")
Compass.text:SetFont(FANCY_FONT, 15, "OUTLINE")
Compass.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
if SHOW_ARROW then
    Compass.text:SetPoint("LEFT", Compass.arrow, "RIGHT", 6, 0)
else
    Compass.arrow:Hide()
    Compass.text:SetPoint("CENTER")
end

Compass.fade = addFade(Compass, 0.6)

-- Fast aiming loop. The full scan runs every 0.1 s and only picks the target;
-- here, every frame, the arrow follows the way the character is facing, and
-- every 0.05 s the bearing and distance follow the way the player is moving.
local aimClock = 0
Compass:SetScript("OnUpdate", function(self, elapsed)
    local target = ns.compassTarget
    if not target then return end
    aimClock = aimClock + elapsed
    if aimClock >= 0.05 then
        aimClock = 0
        local pos = ns.GetPlayerPos()
        if pos then
            self.bearing = ns.DirectionTo(target, pos)
            local dist = ns.Distance(target, pos)
            if not dist then ns.compassTarget = nil; self:Hide(); return end
            local d = math.floor(dist + 0.5)
            if d < ns.COMPASS_MIN then
                ns.compassTarget = nil
                self:Hide()
                return
            end
            if d ~= self.shownDist then
                self.shownDist = d
                self.text:SetText(L.COMPASS:format(d))
            end
        end
    end
    local facing = GetPlayerFacing()
    if facing and self.bearing then self.arrow:SetRotation(self.bearing - facing) end
end)

ns.Listen("COMPASS", function(dist, angle)
    if not dist then
        Compass:Hide()
        return
    end
    if not Compass:IsShown() then Compass:Show(); Compass.fade:Play() end
    Compass.shownDist = math.floor(dist + 0.5)
    Compass.text:SetText(L.COMPASS:format(Compass.shownDist))
    if angle and SHOW_ARROW then
        Compass.arrow:Show()
        Compass.arrow:SetRotation(angle)
    else
        Compass.arrow:Hide()
    end
end)

-------------------------------------------------------------------------------
-- Mass grave warning
-------------------------------------------------------------------------------
ns.Listen("GRAVE", function(n)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(L.MASS_GRAVE:format(n), 0.9, 0.3, 0.3) end
    safeSound("RAID_WARNING", 8959)
end)

