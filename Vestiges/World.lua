-- Vestiges - World: position, proximity discovery, deaths, engraving

local ADDON, ns = ...
local L = ns.L

local READ_RADIUS     = 10    -- yards: the popup appears (scan every 0.1 s: a mount moves ~1.5 yd per scan)
local COMPASS_RADIUS  = 200   -- yards: you sense the nearest undiscovered vestige and the compass guides you...
local COMPASS_MIN     = 15    -- hides closer than this: the last yards are found by eye
ns.COMPASS_MIN = COMPASS_MIN
local GRAVE_RADIUS    = 25
local GRAVE_MIN       = 4
local REARM_MARGIN    = 5     -- re-armed beyond READ_RADIUS + this (15 yd)
local GRAVE_WARN_GAP  = 10 * 60

-- A vestige is "discovered" once its popup has been shown, or when it is the
-- one we just engraved and are still standing on. The compass and the popup
-- both work on vestiges that are NOT discovered. A discovered vestige is armed
-- again as soon as the player steps REARM_MARGIN yards beyond reading range:
-- the compass points back to it and walking up to it reopens the popup.
-- (Session only: nothing is saved, so /reload simply re-arms everything.)
local justEngraved, shown, sensed = {}, {}, {}

local function discovered(e)
    return justEngraved[e.id] or shown[e.id]
end

-------------------------------------------------------------------------------
-- Position (open world only: every API here is restricted in instances)
-------------------------------------------------------------------------------
function ns.GetPlayerPos()
    if IsInInstance() then return nil end
    local posY, posX, _, inst = UnitPosition("player")
    if not posY or ns.IsSecret(posY) or ns.IsSecret(posX) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local p = C_Map.GetPlayerMapPosition(map, "player")
    if not p then return nil end
    local mx, my = p:GetXY()
    if not mx or (mx == 0 and my == 0) then return nil end
    -- wx = north axis, wy = west axis (WoW world coordinates)
    return { map = map, x = mx * 10000, y = my * 10000, inst = inst, wx = posX, wy = posY }
end

-------------------------------------------------------------------------------
-- Engraving
-------------------------------------------------------------------------------
-- On a flight path the world rushes by: nothing is sensed, read or engraved.
local function onTaxi() return UnitOnTaxi and UnitOnTaxi("player") and true or false end
ns.OnTaxi = onTaxi

function ns.CanEngrave()
    if ns.IsTrial() then return false, L.TRIAL end
    if onTaxi() then return false, L.CANT_HERE end
    if InCombatLockdown() or UnitAffectingCombat("player") then return false, L.CANT_HERE end
    if not ns.GetPlayerPos() then return false, L.CANT_HERE end
    return true
end

function ns.Engrave(t1, w1, c, t2, w2)
    local ok, why = ns.CanEngrave()
    if not ok then ns.Print(why); return false end
    if not ns.RenderPhrase(t1, w1, c, t2, w2) then return false end
    local pos = ns.GetPlayerPos()
    local e = {
        id = ns.NewId(), author = ns.Me(),
        map = pos.map, x = math.floor(pos.x + 0.5), y = math.floor(pos.y + 0.5),
        inst = pos.inst, wx = math.floor(pos.wx + 0.5), wy = math.floor(pos.wy + 0.5),
        t1 = t1, w1 = w1, c = c or 0, t2 = (c and c > 0) and t2 or 0, w2 = (c and c > 0) and w2 or 0,
        ts = ns.Now(),
    }
    local _, evicted = ns.AddMessage(e)
    justEngraved[e.id] = true            -- don't pop our own message at our feet
    ns.QueueOwn(e)   -- broadcast 2-4 min later (see Net.lua)
    ns.Print(L.ENGRAVED_OK)
    if evicted then ns.Print(L.LIMIT) end
    PlaySound(SOUNDKIT and SOUNDKIT.UI_PROFESSION_HAT_EQUIP or 1203)
    return true
end

function ns.Vote(id, v)
    if ns.seeds[id] then
        -- Seeds are identical on every client: votes stay local.
        if ns.VoteSeed(id, v) then ns.Print(v > 0 and L.APPRAISED or L.DISPARAGED) end
        return
    end
    if ns.IsTrial() then ns.Print(L.TRIAL); return end
    if ns.ApplyVote(id, ns.Me(), v, ns.Now()) then
        ns.Send(table.concat({ "V", id, v }, ":"), true)
        ns.Print(v > 0 and L.APPRAISED or L.DISPARAGED)
    end
end

-------------------------------------------------------------------------------
-- Deaths
-------------------------------------------------------------------------------
ns.On("PLAYER_DEAD", function()
    local pos = ns.GetPlayerPos()
    if not pos then return end
    local _, class = UnitClass("player")
    local e = {
        id = ns.NewId(), author = ns.Me(),
        map = pos.map, x = math.floor(pos.x + 0.5), y = math.floor(pos.y + 0.5),
        inst = pos.inst, wx = math.floor(pos.wx + 0.5), wy = math.floor(pos.wy + 0.5),
        lvl = UnitLevel("player") or 1, class = class or "WARRIOR", ts = ns.Now(),
    }
    ns.AddDeath(e)
    ns.QueueOwn(e)   -- broadcast 10-15 min later: never a live position (see Net.lua)
end)

-------------------------------------------------------------------------------
-- Direction
-------------------------------------------------------------------------------
-- Bearing of an entry from the player, in radians, using the same convention as
-- GetPlayerFacing: 0 = north, growing counter-clockwise (pi/2 = west).
-- Preferred path: the map's own geometry (map x grows east, map y grows south),
-- which is documented and unambiguous. World axes (x north, y west) are only
-- the fallback for an entry engraved on another map than the one we are on.
function ns.DirectionTo(e, pos)
    if e.map == pos.map and C_Map.GetMapWorldSize then
        local w, h = C_Map.GetMapWorldSize(pos.map)
        if w and h and w > 0 and h > 0 then
            local west  = -(e.x - pos.x) / 10000 * w
            local north = -(e.y - pos.y) / 10000 * h
            return math.atan2(west, north), "map"
        end
    end
    if not e.wx then return 0, "none" end
    return math.atan2(e.wy - pos.wy, e.wx - pos.wx), "world"
end

local function degrees(rad)
    local d = math.deg(rad) % 360
    if d > 180 then d = d - 360 end
    return d
end

-------------------------------------------------------------------------------
-- Diagnostics (/vg where) and preview (/vg demo)
-------------------------------------------------------------------------------
-- /vg where is a troubleshooting tool: French or English only, on purpose.
local function tr(fr, en) return ns.isFR and fr or en end

function ns.Diagnose()
    local pos = ns.GetPlayerPos()
    if not pos then ns.Print(tr("position indisponible (instance ou position de carte inconnue)", "position unavailable (instance, or unknown map position)")); return end
    local facing = GetPlayerFacing()
    ns.Print(tr("carte %d  en %.1f, %.1f  monde %.0f, %.0f  orientation %s", "map %d  at %.1f, %.1f  world %.0f, %.0f  facing %s"),
        pos.map, pos.x / 100, pos.y / 100, pos.wx, pos.wy, facing and ("%.0f°"):format(degrees(facing)) or "nil")
    local best, bestD
    ns.ForEachNearPlayer(pos, COMPASS_RADIUS, function(e, d)
        if e.kind == "msg" and (not bestD or d < bestD) then best, bestD = e, d end
    end)
    if not best then ns.Print(tr("aucun vestige à moins de %d m", "no vestige within %d yd"), COMPASS_RADIUS); return end
    local readAt = ns.db.read[best.id]
    local yes, no = tr("oui", "yes"), tr("non", "no")
    local function yn(v) return v and yes or no end
    ns.Print(tr("plus proche : %s%s à %.0f m, visible : %s, découvert : %s (dernier affichage : %s), fenêtres : %s, combat : %s",
            "nearest %s%s: %.0f yd, visible: %s, discovered: %s (last shown %s), popups: %s, combat: %s"),
        best.id, best.seed and tr(" (Gardien)", " (Keeper)") or "", bestD, yn(ns.IsVisible(best)),
        yn(discovered(best) and true or false),
        readAt and (ns.Ago(readAt)) or tr("jamais", "never"), yn(ns.db.settings.popups),
        yn(UnitAffectingCombat("player") and true or false))
    ns.Print(tr("la fenêtre s'ouvre à moins de %d m d'un vestige non découvert (reculer de %d m la réarme)",
            "popup needs: within %d yd of a vestige not discovered yet (step %d yd away to re-arm it)"),
        READ_RADIUS, READ_RADIUS + REARM_MARGIN)
    ns.Print(tr("taille de la carte : %s", "map size: %s"),
        ns.MapSize(pos.map) and ("%.0f x %.0f"):format(ns.MapSize(pos.map)) or tr("inconnue", "unknown"))
end

-- /vg demo: a made-up vestige, to see the popup. Nothing is saved or sent;
-- its buttons (and "Don't show again" with its Undo) only play the animation.
-- /vg demo keeper: the same with a Keeper vestige.
function ns.Demo(keeper)
    local word = ns.Words[75] and 75 or 1
    local e = { id = "demo000000", kind = "msg", demo = true, author = "Lyra-Ysondre", ts = ns.Now() - 7200,
        t1 = 12, w1 = word, c = 0, t2 = 0, w2 = 0, score = 7, map = 0, x = 0, y = 0 }
    if keeper then e.seed, e.author, e.score = true, "SEED", 0 end
    ns.Fire("READ", e, true)
end

-------------------------------------------------------------------------------
-- Proximity loop
-------------------------------------------------------------------------------
local lastGraveWarn = 0

local function scan()
    if not ns.db then return end
    local pos = ns.GetPlayerPos()
    if not pos or onTaxi() then ns.compassTarget = nil; ns.Fire("COMPASS", nil); return end

    local nearest, nearestD
    local toRead, toReadD
    local graves = 0
    local now = ns.Now()

    ns.ForEachNearPlayer(pos, COMPASS_RADIUS, function(e, d)
        if e.kind == "msg" then
            if ns.IsVisible(e) then
                if d > READ_RADIUS + REARM_MARGIN then justEngraved[e.id], shown[e.id] = nil, nil end
                if not discovered(e) and not ns.db.hidden[e.id] then
                    -- The compass only hunts for treasure: vestiges never found
                    -- before (not ours, not already discovered).
                    local hunt = e.author ~= ns.Me() and not ns.db.discovered[e.id]
                    if hunt and (not nearestD or d < nearestD) then nearest, nearestD = e, d end
                    if d <= READ_RADIUS and (not toReadD or d < toReadD) then toRead, toReadD = e, d end
                end
            end
        elseif d <= GRAVE_RADIUS then
            graves = graves + 1
        end
    end)

    -- First time an undiscovered vestige comes within range: the player
    -- "senses" it (once per session per vestige), like spotting a node.
    if nearest and not sensed[nearest.id] then
        sensed[nearest.id] = true
        ns.Fire("SENSED", nearest)
    end

    if ns.db.settings.compass and nearest and nearestD >= COMPASS_MIN then
        local facing = GetPlayerFacing()
        local bearing = ns.DirectionTo(nearest, pos)
        ns.compassTarget = nearest
        ns.Fire("COMPASS", nearestD, facing and (bearing - facing) or nil)
    else
        ns.compassTarget = nil
        ns.Fire("COMPASS", nil)
    end

    if toRead and ns.db.settings.popups and not UnitAffectingCombat("player") then
        ns.db.read[toRead.id] = now
        shown[toRead.id] = true
        local first = ns.MarkDiscovered(toRead)
        ns.Fire("READ", toRead, first)
    end

    if ns.db.settings.deaths and graves >= GRAVE_MIN and GetTime() - lastGraveWarn > GRAVE_WARN_GAP then
        lastGraveWarn = GetTime()
        ns.Fire("GRAVE", graves)
    end
end
ns.Scan = scan

ns.On("PLAYER_LOGIN", function()
    C_Timer.NewTicker(0.1, scan)
    C_Timer.NewTicker(3600, function() if ns.db then ns.Prune(); ns.Fire("DATA_CHANGED") end end)
end)
