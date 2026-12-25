-- Vestiges - Core: settings, utilities, events, loading and upgrading saved data

local ADDON, ns = ...
local L = ns.L

ns.MAX_PER_AUTHOR = 12              -- active vestiges per author (oldest fades)
ns.MSG_TTL        = 21 * 86400      -- normal lifetime
ns.GOOD_TTL       = 60 * 86400      -- lifetime once well appraised
ns.GOOD_SCORE     = 3
ns.HIDE_SCORE     = -3              -- disparaged below this: hidden
ns.DEATH_TTL      = 7 * 86400
ns.MAX_DEATHS     = 4000
ns.CELL           = 64              -- spatial grid cell size (yards)
ns.SEED_RETIRE_COUNT  = 3           -- player vestiges needed nearby to retire a seed
ns.SEED_RETIRE_RADIUS = 60
ns.PENDING_VOTE_TTL   = 7 * 86400  -- a vote waits this long for its vestige
ns.PENDING_VOTE_MAX   = 400        -- waiting votes, all voters together
ns.PENDING_VOTE_PER   = 40         -- waiting votes from one voter

local DEFAULTS = {
    version  = 1,    -- saved data version, see MIGRATIONS (1: saves before numbered versions)
    settings = { compass = true, deaths = true, popups = true, minimap = true },
    msgs     = {},
    deaths   = {},
    votes    = {},   -- [id] = { [voter] = 1 | -1 }
    voteTs   = {},   -- [id] = { [voter] = server time of that vote } (v1.8.0: the latest wins)
    pendingVotes = {}, -- [id] = { [voter] = { v, t, at } }: votes on a vestige not received yet
    read     = {},   -- [id] = last time the popup was shown
    seedVotes = {},  -- [seedId] = 1 | -1  (local only, seeds never travel)
    discovered = {}, -- [id] = time first read on the spot (unlocks the text on the map)
    hidden   = {},   -- [id] = time the player chose never to see it again (local only)
    erased   = {},   -- [id] = { a = author, t = expiry }: erased by its author, never taken back
    outbox   = {},   -- own vestiges and deaths waiting for their delayed broadcast
}

-------------------------------------------------------------------------------
-- Utilities
-------------------------------------------------------------------------------
function ns.Print(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    print("|cffd8b56aVestiges|r " .. msg)
end

function ns.Now()
    return (GetServerTime and GetServerTime()) or time()
end

local myName
function ns.Me()
    if not myName then
        local name, realm = UnitFullName("player")
        realm = realm and realm ~= "" and realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or "?"
        myName = (name or "?") .. "-" .. realm
    end
    return myName
end

-- Normalizes a sender to "Name-Realm".
function ns.FullName(name)
    if not name or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or select(2, UnitFullName("player")) or "?"
    return name .. "-" .. realm
end

function ns.ShortName(full)
    return (full and full:match("^([^-]+)")) or "?"
end

local ID_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"
function ns.NewId()
    local t = {}
    for i = 1, 10 do
        local r = math.random(1, #ID_CHARS)
        t[i] = ID_CHARS:sub(r, r)
    end
    return table.concat(t)
end

function ns.Ago(ts)
    local d = math.max(0, ns.Now() - (ts or 0))
    if d < 3600 then return L.AGO_MIN:format(math.max(1, math.floor(d / 60))) end
    if d < 86400 then return L.AGO_HOUR:format(math.floor(d / 3600)) end
    return L.AGO_DAY:format(math.floor(d / 86400))
end

function ns.IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        eventFrame:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end
-- An error stops only its own handler, and still reaches the game's error handler.
local function run(name, fn, ...)
    local ok, err = pcall(fn, ...)
    if ok then return end
    if ns.debug then ns.Print("|cffff5555%s|r %s", name, tostring(err)) end
    geterrorhandler()(err)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do run(event, fn, ...) end
end)

-- Lightweight internal callbacks (UI refresh etc.)
local callbacks = {}
function ns.Listen(name, fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name], fn)
end
function ns.Fire(name, ...)
    for _, fn in ipairs(callbacks[name] or {}) do run(name, fn, ...) end
end

-------------------------------------------------------------------------------
-- Bootstrap
-------------------------------------------------------------------------------
local function copyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            copyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-------------------------------------------------------------------------------
-- Saved data versions
-- MIGRATIONS[v] upgrades a save from version v - 1 to v, once. Saves made before
-- numbered versions carry version 1. A save from a newer version of the addon is
-- left as it is. Never edit a published migration: add a new one.
-------------------------------------------------------------------------------
local SCHEMA = 2
local MIGRATIONS = {
    -- 2: the fixes earlier versions applied at every login, now applied once.
    [2] = function(db)
        -- Saves from before the lifetime counter: start from the valid discoveries
        -- (before pruning, so nothing found is lost), without own vestiges or leftovers.
        if db.discoveredTotal == nil then db.discoveredTotal = ns.ValidDiscoveries() end
        -- Before 1.7.0 a disparaged Keeper vestige vanished for good: it is now
        -- hidden, which can be undone. Applied once, so that /vg unhide sticks.
        for id, v in pairs(db.seedVotes) do
            if v == -1 and ns.seeds[id] and not db.hidden[id] then db.hidden[id] = ns.Now() end
        end
    end,
}

local function migrate(db)
    local from = tonumber(db.version) or 1
    if from > SCHEMA then return end
    for v = from + 1, SCHEMA do MIGRATIONS[v](db) end
    db.version = SCHEMA
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    VestigesDB = VestigesDB or {}
    copyDefaults(VestigesDB, DEFAULTS)
    ns.db = VestigesDB
    -- Entries loaded from disk lost their 'kind' only if the file was edited by hand.
    for _, e in pairs(ns.db.msgs) do e.kind = "msg" end
    for _, e in pairs(ns.db.deaths) do e.kind = "death" end
    for _, s in ipairs(ns.SEEDS or {}) do
        if ns.ValidSeed(s) then ns.seeds[s.id] = ns.SeedEntry(s) end
    end
    migrate(ns.db)   -- after the seeds are known, before pruning
    ns.Prune()
    ns.RebuildIndexes()
    ns.UpdateSeedRetirement()
    ns.Fire("DB_READY")
end)

