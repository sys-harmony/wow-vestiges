-- Vestiges - Composer: the window that engraves a new vestige

local ADDON, ns = ...
local L = ns.L
local FANCY_FONT, makeButton = ns.Style.FANCY_FONT, ns.Style.makeButton -- UI.lua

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
