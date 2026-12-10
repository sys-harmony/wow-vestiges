-- Vestiges - UI: discovery popup, compass, composer, world map pins

local ADDON, ns = ...
local L = ns.L

local FANCY_FONT = "Fonts\\MORPHEUS.ttf"
local GOLD = { 0.85, 0.71, 0.42 }
local SEED_TINT = { 0.62, 0.86, 1 }   -- the Keeper's vestiges glow pale blue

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
Reader.rune:SetTexture("Interface\\Icons\\INV_Misc_Rune_01")
Reader.rune:SetTexCoord(0.08, 0.92, 0.08, 0.92)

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
        self.rune:SetVertexColor(SEED_TINT[1], SEED_TINT[2], SEED_TINT[3])
    else
        self.meta:SetText(L.BY:format(ns.ShortName(e.author), ns.Ago(e.ts)))
        self.rune:SetVertexColor(1, 1, 1)
    end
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

-------------------------------------------------------------------------------
-- Composer
-------------------------------------------------------------------------------
local Composer
local state = { t1 = 1, w1 = 1, c = 0, t2 = 1, w2 = 1 }

local function hasModernDropdown()
    return MenuUtil ~= nil and C_XMLUtil and C_XMLUtil.GetTemplateInfo
        and C_XMLUtil.GetTemplateInfo("WowStyle1DropdownTemplate") ~= nil
end

-- Creates a picker: modern dropdown when available, cycling button otherwise.
-- spec = { count = fn, text = fn(i), get = fn, set = fn(i), allowZero, categorize }
local function makePicker(parent, label, spec, width)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, 44)
    holder.label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    holder.label:SetPoint("TOPLEFT")
    holder.label:SetText(label)

    if hasModernDropdown() then
        local dd = CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate")
        dd:SetPoint("TOPLEFT", holder.label, "BOTTOMLEFT", -2, -3)
        dd:SetWidth(width)
        dd:SetupMenu(function(_, root)
            root:SetScrollMode(320)
            local function radio(menu, i)
                menu:CreateRadio(spec.text(i),
                    function(v) return spec.get() == v end,
                    function(v) spec.set(v); ns.ComposerRefresh() end, i)
            end
            if spec.allowZero then radio(root, 0) end
            if spec.categorize then
                for cat, catName in ipairs(ns.Categories) do
                    local sub = root:CreateButton(catName)
                    sub:SetScrollMode(320)
                    for _, i in ipairs(spec.list()) do
                        if ns.Words[i].cat == cat then radio(sub, i) end
                    end
                end
            else
                for i = 1, spec.count() do radio(root, i) end
            end
        end)
        holder.control = dd
        holder.Update = function() dd:GenerateMenu() end
    else
        local b = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT", holder.label, "BOTTOMLEFT", 0, -3)
        b:SetSize(width, 22)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, button)
            if spec.list then   -- words: step through the known indices (they have gaps)
                local list, pos = spec.list(), 1
                for k, v in ipairs(list) do if v == spec.get() then pos = k end end
                pos = pos + (button == "RightButton" and -1 or 1)
                if pos > #list then pos = 1 elseif pos < 1 then pos = #list end
                spec.set(list[pos]); ns.ComposerRefresh()
                return
            end
            local lo = spec.allowZero and 0 or 1
            local n, i = spec.count(), spec.get() + (button == "RightButton" and -1 or 1)
            if i > n then i = lo elseif i < lo then i = n end
            spec.set(i); ns.ComposerRefresh()
        end)
        holder.control = b
        holder.Update = function() b:SetText(spec.text(spec.get())) end
    end
    function holder:SetEnabledState(on)
        self:SetAlpha(on and 1 or 0.35)
        if self.control.SetEnabled then self.control:SetEnabled(on) end
    end
    return holder
end

local function buildComposer()
    local f = CreateFrame("Frame", "VestigesComposer", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 360)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "VestigesComposer")   -- Escape closes it

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", 0, -5)
    f.title:SetText(L.COMPOSE_TITLE)

    local W = 200
    local function tplText(i) return ns.TemplateLabel(i) end
    local function wordText(i) return ns.Words[i].text end

    f.t1 = makePicker(f, L.TEMPLATE, { count = function() return #ns.Templates end, text = tplText,
        get = function() return state.t1 end, set = function(i) state.t1 = i end }, W)
    f.t1:SetPoint("TOPLEFT", 20, -40)
    f.w1 = makePicker(f, L.WORD, { count = function() return #ns.WordOrder end, list = function() return ns.WordOrder end, text = wordText, categorize = true,
        get = function() return state.w1 end, set = function(i) state.w1 = i end }, W)
    f.w1:SetPoint("TOPLEFT", f.t1, "TOPRIGHT", 20, 0)

    f.c = makePicker(f, L.CONJ, { count = function() return #ns.Conjunctions end, allowZero = true,
        text = function(i) return i == 0 and L.NONE or ns.Conjunctions[i] end,
        get = function() return state.c end, set = function(i) state.c = i end }, W)
    f.c:SetPoint("TOPLEFT", f.t1, "BOTTOMLEFT", 0, -14)

    f.t2 = makePicker(f, L.TEMPLATE, { count = function() return #ns.Templates end, text = tplText,
        get = function() return state.t2 end, set = function(i) state.t2 = i end }, W)
    f.t2:SetPoint("TOPLEFT", f.c, "BOTTOMLEFT", 0, -14)
    f.w2 = makePicker(f, L.WORD, { count = function() return #ns.WordOrder end, list = function() return ns.WordOrder end, text = wordText, categorize = true,
        get = function() return state.w2 end, set = function(i) state.w2 = i end }, W)
    f.w2:SetPoint("TOPLEFT", f.t2, "TOPRIGHT", 20, 0)

    f.preview = f:CreateFontString(nil, "OVERLAY")
    f.preview:SetFont(FANCY_FONT, 19, "")
    f.preview:SetTextColor(1, 0.95, 0.82)
    f.preview:SetPoint("TOPLEFT", f.t2, "BOTTOMLEFT", 0, -18)
    f.preview:SetPoint("RIGHT", -20, 0)
    f.preview:SetJustifyH("CENTER")
    f.preview:SetWordWrap(true)

    f.engrave = makeButton(f, L.ENGRAVE, 140)
    f.engrave:SetPoint("BOTTOMRIGHT", -16, 14)
    f.engrave:SetScript("OnClick", function()
        local c = state.c
        local engrave = f.handler or ns.Engrave
        if engrave(state.t1, state.w1, c, c > 0 and state.t2 or 0, c > 0 and state.w2 or 0) then f:Hide() end
    end)
    f.cancel = makeButton(f, L.CANCEL, 100)
    f.cancel:SetPoint("RIGHT", f.engrave, "LEFT", -6, 0)
    f.cancel:SetScript("OnClick", function() f:Hide() end)

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
    f.status:SetPoint("BOTTOMLEFT", 20, 20)
    f.status:SetPoint("RIGHT", f.cancel, "LEFT", -8, 0)
    f.status:SetJustifyH("LEFT")

    f:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + elapsed
        if self.acc < 0.5 then return end
        self.acc = 0
        local ok, why = (self.canEngrave or ns.CanEngrave)()
        self.engrave:SetEnabled(ok)
        self.status:SetText(ok and "" or why)
    end)
    f:Hide()
    return f
end

function ns.ComposerRefresh()
    if not Composer then return end
    local on = state.c > 0
    Composer.t2:SetEnabledState(on)
    Composer.w2:SetEnabledState(on)
    for _, k in ipairs({ "t1", "w1", "c", "t2", "w2" }) do Composer[k].Update() end
    Composer.preview:SetText("« " .. (ns.RenderPhrase(state.t1, state.w1, state.c,
        on and state.t2 or 0, on and state.w2 or 0) or "") .. " »")
end

-- opts (optional, used by Vestiges_Atelier): { handler = fn(t1,w1,c,t2,w2) -> bool,
--   canEngrave = fn() -> ok, reason, title = string }
function ns.OpenComposer(opts)
    Composer = Composer or buildComposer()
    if Composer:IsShown() then Composer:Hide(); return end
    opts = opts or {}
    Composer.handler, Composer.canEngrave = opts.handler, opts.canEngrave
    Composer.title:SetText(opts.title or L.COMPOSE_TITLE)
    ns.ComposerRefresh()
    Composer:Show()
end

-------------------------------------------------------------------------------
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
