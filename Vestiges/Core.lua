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
ns.MAX_MSGS       = 8000            -- beyond this, vestiges are only taken from their author
ns.MAX_ERASED     = 2000            -- beyond this, no erasure of a vestige we do not know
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

-- One form per player, whatever the game gives: "First Surname" (WoW Forever, with or
-- without a realm after it) reads "First-Surname"; a name alone gets the realm.
function ns.FullName(name)
    if not name or name == "" then return nil end
    local first, second = name:match("^([^ -]+)[ -]+([^ -]+)")
    if first then return first .. "-" .. second end
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or select(2, UnitFullName("player")) or "?"
    return name .. "-" .. realm
end

-- How versions before 1.11.0 signed for this character.
local function oldSignature()
    local name, second = UnitFullName("player")
    second = second and second ~= "" and second or (GetNormalizedRealmName and GetNormalizedRealmName()) or "?"
    return (name or "?") .. "-" .. second
end

-- This character's name, in the form of FullName. Kept once logged in: it may be incomplete before.
local myName, loggedIn
function ns.Me()
    if myName then return myName end
    local name, surname = UnitName("player")   -- on WoW Forever, the second value is the surname
    local known = name and not ns.IsSecret(name) and not ns.IsSecret(surname) and surname and surname ~= ""
    local full = ns.FullName(known and name .. "-" .. surname or oldSignature())
    if loggedIn then myName = full end
    return full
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
local SCHEMA = 3

-- Rewrites the names of voters. Two names of one player leave one vote: the latest.
local function renameVoters(db, rename)
    for id, votes in pairs(db.votes) do
        local times, newVotes, newTimes = db.voteTs[id] or {}, {}, {}
        for who, v in pairs(votes) do
            local name, t = rename(who), times[who] or 1   -- 1: a vote from before vote times
            if not newVotes[name] or t > newTimes[name] then newVotes[name], newTimes[name] = v, t end
        end
        db.votes[id], db.voteTs[id] = newVotes, newTimes
        ns.RecomputeScore(id)
    end
    for id, list in pairs(db.pendingVotes) do
        local new = {}
        for who, p in pairs(list) do
            local name = rename(who)
            if type(p) == "table" and (not new[name] or p.t > new[name].t) then new[name] = p end
        end
        db.pendingVotes[id] = new
    end
    for _, gone in pairs(db.erased) do
        if type(gone) == "table" and gone.a then gone.a = rename(gone.a) end
    end
end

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
    -- 3: other players were written "First Surname-Realm", which never matched the
    -- "First-Surname" that signs their vestiges: votes counted twice, erasures were ignored.
    [3] = function(db)
        renameVoters(db, function(who) return who:find(" ", 1, true) and ns.FullName(who) or who end)
        for id, gone in pairs(db.erased) do
            local e = db.msgs[id]
            if e and type(gone) == "table" and gone.a == e.author then ns.RemoveEntry(e) end
        end
    end,
}

local function migrate(db)
    local from = tonumber(db.version) or 1
    if from > SCHEMA then return end
    for v = from + 1, SCHEMA do MIGRATIONS[v](db) end
    db.version = SCHEMA
end

-- What this character signed before 1.11.0 stays theirs, should that signature differ from
-- today's. A relayed entry may come from a namesake: it is left alone.
local function adoptOldSignature(db)
    local old, me = oldSignature(), ns.Me()
    if old == me or db.version > SCHEMA then return end
    for _, store in ipairs({ db.msgs, db.deaths }) do
        for _, e in pairs(store) do
            if e.author == old and not e.relayed then e.author = me end
        end
    end
    renameVoters(db, function(who) return who == old and me or who end)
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

ns.On("PLAYER_LOGIN", function()   -- before the other files' handlers
    loggedIn = true
    adoptOldSignature(ns.db)
end)
