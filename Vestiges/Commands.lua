-- Vestiges - Commands: /vestiges (/vg), the erase dialog, the addon menu entry

local ADDON, ns = ...
local L = ns.L

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
local function toggle(key, label)
    ns.db.settings[key] = not ns.db.settings[key]
    ns.Print(L.TOGGLED, label, ns.db.settings[key] and L.ON or L.OFF)
    ns.Fire("SETTINGS_CHANGED", key)
end

function ns.PrintStats()
    local m, d, s = ns.Counts()
    ns.Print(L.STATS, m, s, d, ns.NetReady and ns.NetReady() and L.NET_ON or L.NET_OFF)
end

SLASH_VESTIGES1, SLASH_VESTIGES2 = "/vestiges", "/vg"
SlashCmdList.VESTIGES = function(input)
    local cmd = (input or ""):lower():match("^%s*(%S*)")
    if cmd == "" then
        ns.OpenComposer()
    elseif cmd == "stats" then
        ns.PrintStats()
    elseif cmd == "sync" then
        ns.RequestSync(true)
    elseif cmd == "detector" then
        toggle("compass", L.LABEL_COMPASS)
    elseif cmd == "deaths" then
        toggle("deaths", L.LABEL_DEATHS)
    elseif cmd == "popups" then
        toggle("popups", L.LABEL_POPUPS)
    elseif cmd == "minimap" then
        toggle("minimap", L.LABEL_MINIMAP)
    elseif cmd == "purge" then
        wipe(ns.db.msgs); wipe(ns.db.deaths); wipe(ns.db.votes); wipe(ns.db.voteTs); wipe(ns.db.pendingVotes); wipe(ns.db.read); wipe(ns.db.seedVotes); wipe(ns.db.discovered); wipe(ns.db.hidden); ns.db.discoveredTotal = 0
        ns.RebuildIndexes()
        ns.Fire("DATA_CHANGED")
        ns.PrintStats()
    elseif cmd == "debug" then
        ns.debug = not ns.debug
        ns.Print(L.TOGGLED, L.LABEL_DEBUG, ns.debug and L.ON or L.OFF)
    elseif cmd == "hidden" then
        local list = ns.HiddenList()
        if #list == 0 then ns.Print(L.NONE_HIDDEN) else
            for i = 1, math.min(#list, 10) do
                local e = list[i].e
                ns.Print("%d. %s (%s)", i, ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?", ns.Ago(list[i].t))
            end
            ns.Print(L.HIDDEN_LIST, #list)
        end
    elseif cmd == "unhide" then
        local list = ns.HiddenList()
        local arg = (input or ""):lower():match("^%s*%S+%s+(%S+)")
        if #list == 0 then
            ns.Print(L.NONE_HIDDEN)
        elseif arg == "all" then
            for _, h in ipairs(list) do ns.db.hidden[h.e.id] = nil end
            ns.Fire("DATA_CHANGED")
            ns.Print(L.UNHIDDEN_ALL, #list)
        else
            local h = list[tonumber(arg) or 1]
            if h and ns.UnhideVestige(h.e.id) then
                ns.Print(L.UNHIDDEN, ns.RenderPhrase(h.e.t1, h.e.w1, h.e.c, h.e.t2, h.e.w2) or "?")
            else
                ns.Print(L.HIDDEN_LIST, #list)
            end
        end
    elseif cmd == "mine" then
        local list = ns.MyVestiges()
        if #list == 0 then ns.Print(L.MINE_NONE) else
            local pos = ns.GetPlayerPos()
            for i, e in ipairs(list) do
                local where = ""
                if pos and pos.inst == e.inst then where = (" · %d m"):format(math.floor(ns.MapDistance(e, pos) + 0.5)) end
                ns.Print("%d. %s (%s%s)%s", i, ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?",
                    ns.Ago(e.ts), where, ns.OnHold(e) and (" · " .. L.MINE_PENDING) or "")
            end
            ns.Print(L.ERASE_HOW)
        end
    elseif cmd == "delete" then
        local list = ns.MyVestiges()
        local arg = (input or ""):lower():match("^%s*%S+%s+(%S+)")
        local e
        if arg then
            e = list[tonumber(arg) or 0]
        else   -- the nearest of ours, within 30 yd
            local pos, best = ns.GetPlayerPos()
            for _, v in ipairs(list) do
                if pos and v.inst == pos.inst then
                    local d = ns.MapDistance(v, pos)
                    if d <= 30 and (not best or d < best) then e, best = v, d end
                end
            end
        end
        if not e then
            ns.Print(#list == 0 and L.MINE_NONE or L.ERASE_HOW)
        else
            ns.ConfirmErase(e)
        end
    elseif cmd == "where" then
        ns.Diagnose()
    elseif cmd == "demo" then
        ns.Demo((input or ""):lower():match("keeper") ~= nil)
    else
        ns.Print(L.HELP)
    end
end

local function doErase(e)
    local how = ns.EraseOwn(e.id)
    if how == "local" then ns.Print(L.ERASED_LOCAL) elseif how == "net" then ns.Print(L.ERASED_NET) end
end

-- Erasing is final for everyone: ask first (in game, with the standard dialog).
function ns.ConfirmErase(e)
    if not (StaticPopupDialogs and StaticPopup_Show) then doErase(e); return end
    StaticPopupDialogs.VESTIGES_ERASE = StaticPopupDialogs.VESTIGES_ERASE or {
        button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = function(_, data) if data then doErase(data) end end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopupDialogs.VESTIGES_ERASE.text = L.ERASE_CONFIRM
    StaticPopup_Show("VESTIGES_ERASE", ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) or "?", nil, e)
end

-- Addon compartment (minimap addon menu) entry points
function Vestiges_OnCompartmentClick()
    if IsShiftKeyDown() then ns.PrintStats() else ns.OpenComposer() end
end
function Vestiges_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("Vestiges")
    GameTooltip:AddLine(L.COMPARTMENT_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end
function Vestiges_OnCompartmentLeave()
    GameTooltip:Hide()
end
