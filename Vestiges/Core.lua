-- Vestiges - Core: saved data, indexes, events, slash commands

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
    local t, out = {}, nil
    for i = 1, 10 do
        local r = math.random(1, #ID_CHARS)
        t[i] = ID_CHARS:sub(r, r)
    end
    out = table.concat(t)
    return out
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
eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do
        local ok, err = pcall(fn, ...)
        if not ok and ns.debug then ns.Print("|cffff5555%s|r %s", event, tostring(err)) end
    end
end)

-- Lightweight internal callbacks (UI refresh etc.)
local callbacks = {}
function ns.Listen(name, fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name], fn)
end
function ns.Fire(name, ...)
    for _, fn in ipairs(callbacks[name] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok and ns.debug then ns.Print("|cffff5555%s|r %s", name, tostring(err)) end
    end
end

-------------------------------------------------------------------------------
-- Map geometry
-------------------------------------------------------------------------------
-- Size of a map in yards, cached (nil if the client does not know it).
local mapSizes = {}
function ns.MapSize(map)
    local s = mapSizes[map]
    if s == nil then
        local w, h
        if C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(map) end
        s = (w and h and w > 0 and h > 0) and { w, h } or false
        mapSizes[map] = s
    end
    return s and s[1], s and s[2]
end

-- Distance in yards between two points that both carry map coordinates
-- (x, y in 0..10000). Same map only; nil otherwise.
function ns.MapDistance(a, b)
    if a.map ~= b.map then return nil end
    local w, h = ns.MapSize(a.map)
    if not w then return nil end
    local dx, dy = (a.x - b.x) / 10000 * w, (a.y - b.y) / 10000 * h
    return math.sqrt(dx * dx + dy * dy)
end

-- Distance from the player to an entry: map geometry when on the same map
-- (works for map-only seeds), world coordinates otherwise.
function ns.Distance(e, pos)
    local d = ns.MapDistance(e, pos)
    if d then return d end
    if e.wx and e.inst == pos.inst then
        local dx, dy = e.wx - pos.wx, e.wy - pos.wy
        return math.sqrt(dx * dx + dy * dy)
    end
    return nil
end

-------------------------------------------------------------------------------
-- Spatial & map indexes
-------------------------------------------------------------------------------
ns.grid   = {}   -- ["inst:cx:cy"] = { entry, ... }
ns.byMap  = {}   -- [mapID] = { [id] = entry }

local function cellKey(inst, wx, wy)
    return inst .. ":" .. math.floor(wx / ns.CELL) .. ":" .. math.floor(wy / ns.CELL)
end
ns.CellKey = cellKey

-- Map-only entries (Keeper seeds placed from map coordinates) have no world
-- position: they live in byMap only and are matched with map geometry.
local function indexAdd(e)
    if e.wx then
        local k = cellKey(e.inst, e.wx, e.wy)
        local cell = ns.grid[k]
        if not cell then cell = {}; ns.grid[k] = cell end
        cell[#cell + 1] = e
    end
    local m = ns.byMap[e.map]
    if not m then m = {}; ns.byMap[e.map] = m end
    m[e.id] = e
end

local function indexRemove(e)
    local cell = e.wx and ns.grid[cellKey(e.inst, e.wx, e.wy)]
    if cell then
        for i = #cell, 1, -1 do
            if cell[i] == e then table.remove(cell, i) end
        end
    end
    if ns.byMap[e.map] then ns.byMap[e.map][e.id] = nil end
end

ns.seeds = {}    -- [id] = seed entry (shipped with the addon, never networked)

function ns.RebuildIndexes()
    wipe(ns.grid); wipe(ns.byMap)
    for _, e in pairs(ns.seeds) do indexAdd(e) end
    for _, e in pairs(ns.db.msgs) do indexAdd(e) end
    for _, e in pairs(ns.db.deaths) do indexAdd(e) end
end

-- Calls fn(entry, distance) for every entry within radius of (inst, wx, wy).
function ns.ForEachNear(inst, wx, wy, radius, fn)
    local r = math.ceil(radius / ns.CELL)
    local cx, cy = math.floor(wx / ns.CELL), math.floor(wy / ns.CELL)
    local r2 = radius * radius
    for dx = -r, r do
        for dy = -r, r do
            local cell = ns.grid[inst .. ":" .. (cx + dx) .. ":" .. (cy + dy)]
            if cell then
                for i = 1, #cell do
                    local e = cell[i]
                    local ex, ey = e.wx - wx, e.wy - wy
                    local d2 = ex * ex + ey * ey
                    if d2 <= r2 then fn(e, math.sqrt(d2)) end
                end
            end
        end
    end
end

-- Calls fn(entry, distance) for every entry within radius of the player:
-- world grid entries, plus map-only entries of the player's map.
function ns.ForEachNearPlayer(pos, radius, fn)
    ns.ForEachNear(pos.inst, pos.wx, pos.wy, radius, fn)
    for _, e in pairs(ns.byMap[pos.map] or {}) do
        if not e.wx then
            local d = ns.MapDistance(e, pos)
            if d and d <= radius then fn(e, d) end
        end
    end
end

-------------------------------------------------------------------------------
-- Data model
-------------------------------------------------------------------------------
-- A vestige's text can only be read where it stands. Until then the world map
-- shows a sealed rune. Our own vestiges are always readable.
function ns.IsDiscovered(e)
    return e.kind ~= "msg" or e.author == ns.Me() or ns.db.discovered[e.id] ~= nil
end

-- Returns true the first time a vestige is discovered.
function ns.MarkDiscovered(e)
    if ns.db.discovered[e.id] or e.author == ns.Me() then return false end
    ns.db.discovered[e.id] = ns.Now()
    ns.db.discoveredTotal = (ns.db.discoveredTotal or 0) + 1   -- lifetime: never goes down
    ns.Fire("DATA_CHANGED", e.map)
    return true
end

-- Lifetime count of real discoveries. The 'discovered' list is cleaned when a
-- vestige expires (it only says which vestiges on the map are already found);
-- the count is a memory of the hunt and never goes down.
local function validDiscoveries()
    local n, me = 0, ns.Me()
    for id in pairs(ns.db.discovered) do
        local e = ns.db.msgs[id] or ns.seeds[id]
        if e and e.author ~= me then n = n + 1 end
    end
    return n
end

function ns.DiscoveredCount()
    return ns.db.discoveredTotal or validDiscoveries()
end

-- World map: like gathering nodes, a vestige only appears once discovered.
function ns.ShownOnMap(e, showDeaths)
    if not ns.IsVisible(e) then return false end
    if e.kind == "death" then return showDeaths and true or false end
    return ns.IsDiscovered(e)
end

function ns.IsVisible(e)
    if e.kind == "death" then return true end
    if e.seed then return not e.retired end
    return (e.score or 0) > ns.HIDE_SCORE
end

local function recomputeScore(id)
    local e = ns.db.msgs[id]
    if not e then return end
    local s = 0
    for _, v in pairs(ns.db.votes[id] or {}) do s = s + v end
    e.score = s
end

-- Enforces the per-author cap. Returns true if something was evicted.
local function enforceAuthorCap(author)
    local list = {}
    for _, e in pairs(ns.db.msgs) do
        if e.author == author then list[#list + 1] = e end
    end
    if #list <= ns.MAX_PER_AUTHOR then return false end
    table.sort(list, function(a, b) return a.ts > b.ts end)
    for i = ns.MAX_PER_AUTHOR + 1, #list do ns.RemoveEntry(list[i]) end
    return true
end

-------------------------------------------------------------------------------
-- Votes (v1.8.0)
-- One slot per voter and vestige, holding the vote and its server time. The
-- latest vote wins, so a vote can arrive twice, late or out of order: every
-- client ends with the same slot. Votes only ever come from the voter himself
-- (the server vouches for the sender), never relayed by someone else.
-------------------------------------------------------------------------------
local function countPending(voter)
    local all, his, oldest, oldestId, oldestVoter = 0, 0, nil, nil, nil
    for id, list in pairs(ns.db.pendingVotes) do
        for who, p in pairs(list) do
            all = all + 1
            if who == voter then his = his + 1 end
            if not oldest or p.at < oldest then oldest, oldestId, oldestVoter = p.at, id, who end
        end
    end
    return all, his, oldestId, oldestVoter
end

local function dropPending(id, voter)
    local list = ns.db.pendingVotes[id]
    if not list then return end
    list[voter] = nil
    if not next(list) then ns.db.pendingVotes[id] = nil end
end

-- The vestige is not known yet (it may come with the next sync): keep the vote.
local function keepPending(id, voter, v, ts)
    if ns.seeds[id] or ns.db.erased[id] then return false end
    local list = ns.db.pendingVotes[id]
    local old = list and list[voter]
    if old and old.t > ts then return false end
    if not old then
        local all, his, oldestId, oldestVoter = countPending(voter)
        if his >= ns.PENDING_VOTE_PER then return false end   -- one voter cannot fill it
        if all >= ns.PENDING_VOTE_MAX then dropPending(oldestId, oldestVoter) end
    end
    if not list then list = {}; ns.db.pendingVotes[id] = list end
    list[voter] = { v = v, t = ts, at = ns.Now() }
    return true
end

-- ts: server time of the vote (now when it is heard live).
-- Returns true when the vestige's score may have changed.
function ns.ApplyVote(id, voter, v, ts)
    if v ~= 1 and v ~= -1 then return false end
    ts = ts or ns.Now()
    if not ns.db.msgs[id] then keepPending(id, voter, v, ts); return false end
    local votes, times = ns.db.votes[id], ns.db.voteTs[id]
    if not votes then votes = {}; ns.db.votes[id] = votes end
    if not times then times = {}; ns.db.voteTs[id] = times end
    if times[voter] and ts < times[voter] then return false end   -- older than what we hold
    if votes[voter] == v then
        if ts > (times[voter] or 0) then times[voter] = ts end
        return false
    end
    votes[voter], times[voter] = v, ts
    recomputeScore(id)
    ns.Fire("DATA_CHANGED", ns.db.msgs[id].map)
    return true
end

-- The vestige has just arrived: votes that were waiting for it count now.
local function applyPending(id)
    local list = ns.db.pendingVotes[id]
    if not list then return end
    ns.db.pendingVotes[id] = nil
    for voter, p in pairs(list) do ns.ApplyVote(id, voter, p.v, p.t) end
end

function ns.PendingVoteCount() return (countPending(nil)) end

function ns.AddMessage(e)
    if ns.db.msgs[e.id] or ns.seeds[e.id] then return false end
    local gone = ns.db.erased[e.id]
    if gone and gone.a == e.author then return false end   -- erased by its author: refused
    e.kind = "msg"
    e.score = e.score or 0
    ns.db.msgs[e.id] = e
    indexAdd(e)
    applyPending(e.id)
    recomputeScore(e.id)
    local evicted = enforceAuthorCap(e.author)
    ns.Fire("DATA_CHANGED", e.map)
    return true, evicted
end

function ns.AddDeath(e)
    if ns.db.deaths[e.id] then return false end
    e.kind = "death"
    ns.db.deaths[e.id] = e
    indexAdd(e)
    ns.Fire("DATA_CHANGED", e.map)
    return true
end

function ns.RemoveEntry(e)
    indexRemove(e)
    if e.kind == "death" then
        ns.db.deaths[e.id] = nil
    else
        ns.db.msgs[e.id] = nil
        ns.db.votes[e.id] = nil
        ns.db.voteTs[e.id] = nil
        ns.db.pendingVotes[e.id] = nil
        ns.db.read[e.id] = nil
    end
end


function ns.MyVote(id)
    if ns.seeds[id] then return ns.db.seedVotes[id] end
    local votes = ns.db.votes[id]
    return votes and votes[ns.Me()]
end

function ns.Prune()
    local now = ns.Now()
    for _, e in pairs(ns.db.msgs) do
        local ttl = (e.score or 0) >= ns.GOOD_SCORE and ns.GOOD_TTL or ns.MSG_TTL
        if now - e.ts > ttl or e.ts > now + 86400 then ns.RemoveEntry(e) end
    end
    local deaths = {}
    for _, e in pairs(ns.db.deaths) do
        if now - e.ts > ns.DEATH_TTL or e.ts > now + 86400 then
            ns.RemoveEntry(e)
        else
            deaths[#deaths + 1] = e
        end
    end
    if #deaths > ns.MAX_DEATHS then
        table.sort(deaths, function(a, b) return a.ts > b.ts end)
        for i = ns.MAX_DEATHS + 1, #deaths do ns.RemoveEntry(deaths[i]) end
    end
    for id in pairs(ns.db.discovered) do
        if not (ns.db.msgs[id] or ns.seeds[id]) then ns.db.discovered[id] = nil end
    end
    for id, t in pairs(ns.db.read) do
        if not (ns.db.msgs[id] or ns.seeds[id]) or now - t > 86400 then ns.db.read[id] = nil end
    end
    for id in pairs(ns.db.hidden) do
        if not (ns.db.msgs[id] or ns.seeds[id]) then ns.db.hidden[id] = nil end
    end
    for id, g in pairs(ns.db.erased) do
        if type(g) ~= "table" or (g.t or 0) < now then ns.db.erased[id] = nil end
    end
    for id in pairs(ns.db.voteTs) do
        if not ns.db.msgs[id] then ns.db.voteTs[id] = nil end
    end
    for id, list in pairs(ns.db.pendingVotes) do
        for voter, p in pairs(list) do
            if type(p) ~= "table" or now - (p.at or 0) > ns.PENDING_VOTE_TTL or ns.db.msgs[id] then list[voter] = nil end
        end
        if not next(list) then ns.db.pendingVotes[id] = nil end
    end
end

-------------------------------------------------------------------------------
-- Erasing your own vestiges, for everyone (v1.7.1).
-- Still waiting in the outbox (first 2-4 minutes): it simply never leaves.
-- Already sent: an X message, accepted only from the author (the server vouches
-- for the sender). Every client keeps a tombstone for the vestige's longest
-- lifetime and refuses it from then on; when the author sees someone still
-- relaying it, his client sends the X again.
-------------------------------------------------------------------------------
function ns.IsErased(id) return ns.db.erased[id] ~= nil end

local function tombstone(id, author)
    ns.db.erased[id] = { a = author, t = ns.Now() + ns.GOOD_TTL }
end

-- From the network: only the author's own X counts.
function ns.ApplyErase(id, sender)
    local e = ns.db.msgs[id]
    if e and e.author ~= sender then return false end
    if ns.db.erased[id] then return false end
    tombstone(id, sender)   -- also for a vestige we have not received yet
    if e then
        ns.RemoveEntry(e)
        ns.db.hidden[id], ns.db.discovered[id] = nil, nil
        ns.Fire("DATA_CHANGED", e.map)
    end
    return true
end

-- Our active vestiges, newest first.
function ns.MyVestiges()
    local me, list = ns.Me(), {}
    for _, e in pairs(ns.db.msgs) do
        if e.author == me then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a.ts > b.ts end)
    return list
end

-- Returns "local" (never left), "net" (erase sent) or nil.
function ns.EraseOwn(id)
    local e = ns.db.msgs[id]
    if not e or e.author ~= ns.Me() then return nil end
    local unsent = ns.OnHold(e)
    for i = #ns.db.outbox, 1, -1 do
        if ns.db.outbox[i].id == id then table.remove(ns.db.outbox, i) end
    end
    ns.RemoveEntry(e)
    ns.db.hidden[id] = nil
    ns.Fire("DATA_CHANGED", e.map)
    if unsent then return "local" end
    tombstone(id, e.author)
    ns.SendErase(id)
    return "net"
end

-------------------------------------------------------------------------------
-- Hidden vestiges: "never show this one again", for this player only. A hidden
-- vestige no longer opens or guides the detector, but stays on the world map
-- (greyed out, right-click to show it again) and in the collection.
-------------------------------------------------------------------------------
function ns.IsHidden(e) return e and ns.db.hidden[e.id] ~= nil or false end

local function entryById(id) return ns.db.msgs[id] or ns.seeds[id] end

function ns.HideVestige(id)
    local e = entryById(id)
    if not e or ns.db.hidden[id] then return false end
    ns.db.hidden[id] = ns.Now()
    ns.Fire("DATA_CHANGED", e.map)
    return true
end

function ns.UnhideVestige(id)
    local e = entryById(id)
    if not ns.db.hidden[id] then return false end
    ns.db.hidden[id] = nil
    ns.Fire("DATA_CHANGED", e and e.map)
    return true
end

-- Hidden vestiges that still exist, most recently hidden first.
function ns.HiddenList()
    local list = {}
    for id, t in pairs(ns.db.hidden) do
        local e = entryById(id)
        if e then list[#list + 1] = { e = e, t = t } end
    end
    table.sort(list, function(a, b) return a.t > b.t end)
    return list
end

function ns.Counts()
    local m, d, s = 0, 0, 0
    for _ in pairs(ns.db.msgs) do m = m + 1 end
    for _ in pairs(ns.db.deaths) do d = d + 1 end
    for _, e in pairs(ns.seeds) do if ns.IsVisible(e) then s = s + 1 end end
    return m, d, s
end

-------------------------------------------------------------------------------
-- Seeds: hand-placed vestiges shipped with the addon. They are local only,
-- can be disparaged (hidden for that player), and retire on their own once
-- real players have engraved enough vestiges around them.
-------------------------------------------------------------------------------
-- A seed needs a map position. World coordinates (wx, wy, inst) are optional:
-- seeds generated from map data have none, Atelier seeds have them.
local SEED_FIELDS = { "map", "x", "y", "t1", "w1" }

function ns.ValidSeed(s)
    if type(s) ~= "table" or type(s.id) ~= "string" or not s.id:match("^s%d%d%d%d%d$") then return false end
    for _, k in ipairs(SEED_FIELDS) do
        if type(s[k]) ~= "number" then return false end
    end
    if s.x < 0 or s.x > 10000 or s.y < 0 or s.y > 10000 then return false end
    local hasWorld = type(s.wx) == "number" and type(s.wy) == "number" and type(s.inst) == "number"
    if (s.wx ~= nil or s.wy ~= nil or s.inst ~= nil) and not hasWorld then return false end
    return ns.RenderPhrase(s.t1, s.w1, s.c or 0, s.t2 or 0, s.w2 or 0) ~= nil
end

local function seedEntry(s)
    local e = {}
    for k, v in pairs(s) do e[k] = v end
    e.kind, e.seed, e.author, e.score, e.retired = "msg", true, "SEED", 0, nil
    e.c, e.t2, e.w2 = e.c or 0, e.t2 or 0, e.w2 or 0
    return e
end

function ns.AddSeed(s)
    if not ns.ValidSeed(s) then return false end
    local old = ns.seeds[s.id]
    if old then indexRemove(old) end
    local e = seedEntry(s)
    ns.seeds[e.id] = e
    indexAdd(e)
    ns.Fire("DATA_CHANGED", e.map)   -- also refreshes seed retirement
    return true
end

function ns.RemoveSeed(id)
    local e = ns.seeds[id]
    if not e then return false end
    indexRemove(e)
    ns.seeds[id] = nil
    ns.Fire("DATA_CHANGED", e.map)
    return true
end

function ns.VoteSeed(id, v)
    if not ns.seeds[id] or (v ~= 1 and v ~= -1) or ns.db.seedVotes[id] == v then return false end
    ns.db.seedVotes[id] = v
    -- Disparaging a Keeper vestige hides it for you (it is the same for everyone,
    -- so there is nobody else to tell); appraising it shows it again.
    if v == -1 then ns.db.hidden[id] = ns.db.hidden[id] or ns.Now() else ns.db.hidden[id] = nil end
    ns.Fire("DATA_CHANGED", ns.seeds[id].map)
    return true
end

function ns.UpdateSeedRetirement(mapID)
    for _, s in pairs(ns.seeds) do
        if not mapID or s.map == mapID then
            local n = 0
            for _, e in pairs(ns.byMap[s.map] or {}) do
                if e.kind == "msg" and not e.seed and (e.score or 0) > ns.HIDE_SCORE then
                    local d = ns.MapDistance(e, s)
                    if d and d <= ns.SEED_RETIRE_RADIUS then n = n + 1 end
                end
            end
            s.retired = (n >= ns.SEED_RETIRE_COUNT) or nil
        end
    end
end

ns.Listen("DATA_CHANGED", function(mapID)
    if ns.db then ns.UpdateSeedRetirement(mapID) end
end)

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
        if db.discoveredTotal == nil then db.discoveredTotal = validDiscoveries() end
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
        if ns.ValidSeed(s) then ns.seeds[s.id] = seedEntry(s) end
    end
    migrate(ns.db)   -- after the seeds are known, before pruning
    ns.Prune()
    ns.RebuildIndexes()
    ns.UpdateSeedRetirement()
    ns.Fire("DB_READY")
end)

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
