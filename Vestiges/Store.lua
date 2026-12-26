-- Vestiges - Store: vestiges and deaths, votes, erasing, hiding, the Keeper's seeds

local ADDON, ns = ...
local indexAdd, indexRemove = ns.IndexAdd, ns.IndexRemove -- Geo.lua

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

-- Lifetime count of discoveries: unlike the 'discovered' list, cleaned as vestiges
-- expire, it never goes down.
local function validDiscoveries()
    local n, me = 0, ns.Me()
    for id in pairs(ns.db.discovered) do
        local e = ns.db.msgs[id] or ns.seeds[id]
        if e and e.author ~= me then n = n + 1 end
    end
    return n
end
ns.ValidDiscoveries = validDiscoveries -- the saved data migrations (Core.lua)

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
ns.RecomputeScore = recomputeScore -- the saved data migrations (Core.lua)

-- An author's oldest vestiges beyond MAX_PER_AUTHOR go. One received from its author
-- (not e.relayed) only gives way to others proven too: relayed ones, maybe forged, just
-- take it out of the sync (e.over) for as long as they stand. Returns true if something
-- was evicted.
local function enforceAuthorCap(author)
    local list = {}
    for _, e in pairs(ns.db.msgs) do
        if e.author == author then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) if a.ts ~= b.ts then return a.ts > b.ts end return a.id < b.id end)
    local proven, evicted = 0, false
    for i, e in ipairs(list) do
        if not e.relayed then proven = proven + 1 end
        e.over = nil
        if i > ns.MAX_PER_AUTHOR then
            if e.relayed or proven > ns.MAX_PER_AUTHOR then
                ns.RemoveEntry(e)
                evicted = true
            else
                e.over = true
            end
        end
    end
    return evicted
end

local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-------------------------------------------------------------------------------
-- Votes
-- One slot per voter and vestige: the vote and its server time. The latest wins, so votes
-- can arrive twice, late or out of order and every client ends with the same score.
-------------------------------------------------------------------------------
local function countPending(voter)
    local all, own, oldest, oldestId, oldestVoter = 0, 0, nil, nil, nil
    for id, list in pairs(ns.db.pendingVotes) do
        for who, p in pairs(list) do
            all = all + 1
            if who == voter then own = own + 1 end
            if not oldest or p.at < oldest then oldest, oldestId, oldestVoter = p.at, id, who end
        end
    end
    return all, own, oldestId, oldestVoter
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
        local all, own, oldestId, oldestVoter = countPending(voter)
        if own >= ns.PENDING_VOTE_PER then return false end   -- one voter cannot fill it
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

-- The author sends a vestige we only had from a relay: their copy is the right one.
local PROVEN_FIELDS = { "map", "x", "y", "inst", "wx", "wy", "t1", "w1", "c", "t2", "w2", "ts" }
local function confirm(known, e)
    indexRemove(known)
    for _, k in ipairs(PROVEN_FIELDS) do known[k] = e[k] end
    known.relayed = nil
    indexAdd(known)
    enforceAuthorCap(known.author)
    ns.Fire("DATA_CHANGED", known.map)
end

-- Adds a vestige, ours or from the network. Returns whether it is new, then whether an
-- older one of its author had to go.
function ns.AddMessage(e)
    local known = ns.db.msgs[e.id]
    if known then
        if known.relayed and not e.relayed and known.author == e.author then confirm(known, e) end
        return false
    end
    if ns.seeds[e.id] then return false end
    local gone = ns.db.erased[e.id]
    if gone and gone.a == e.author then return false end   -- erased by its author: refused
    if e.relayed and count(ns.db.msgs) >= ns.MAX_MSGS then return false end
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
    if e.relayed and count(ns.db.deaths) >= ns.MAX_DEATHS * 1.25 then return false end   -- until the next Prune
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

-- Drops what has expired, and what pointed to it.
function ns.Prune()
    local now = ns.Now()
    for _, e in pairs(ns.db.msgs) do
        local ttl = (e.score or 0) >= ns.GOOD_SCORE and ns.GOOD_TTL or ns.MSG_TTL
        if now - e.ts > ttl or e.ts > now + 86400 then ns.RemoveEntry(e) end
    end
    local aside = {}   -- authors with a vestige out of the sync: there may be room for it now
    for _, e in pairs(ns.db.msgs) do
        if e.over then aside[e.author] = true end
    end
    for author in pairs(aside) do enforceAuthorCap(author) end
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
-- Erasing your own vestiges, for everyone
-- Still in the outbox: it never leaves. Already sent: an X message, and every client keeps
-- a tombstone that refuses the vestige for its longest lifetime. The author sends the X
-- again to whoever still relays it.
-------------------------------------------------------------------------------
function ns.IsErased(id) return ns.db.erased[id] ~= nil end

local function tombstone(id, author)
    ns.db.erased[id] = { a = author, t = ns.Now() + ns.GOOD_TTL }
end

-- From the network: only the author's own X counts.
function ns.ApplyErase(id, sender)
    local e = ns.db.msgs[id]
    if e and e.author ~= sender then return false end
    if ns.db.erased[id] or (not e and count(ns.db.erased) >= ns.MAX_ERASED) then return false end
    tombstone(id, sender)   -- also for a vestige we have not received yet
    if e then
        ns.RemoveEntry(e)
        enforceAuthorCap(e.author)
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
    enforceAuthorCap(e.author)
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
    local s = 0
    for _, e in pairs(ns.seeds) do if ns.IsVisible(e) then s = s + 1 end end
    return count(ns.db.msgs), count(ns.db.deaths), s
end

-------------------------------------------------------------------------------
-- Seeds: the Keeper's vestiges, shipped with the addon and never sent. They can be
-- disparaged, and retire once players have engraved enough vestiges around them.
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
ns.SeedEntry = seedEntry -- loading the seeds (Core.lua)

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

-- Which of the map's seeds step aside for players' vestiges.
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
