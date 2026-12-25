-- Vestiges - Net: wire format, throttled sending, gossip sync
--
-- Transport: hidden addon messages on a custom channel, open world only.
-- Midnight/Forever rules respected: nothing is sent inside instances or during
-- chat lockdown, and incoming secret payloads are ignored.
--
-- Wire format (":"-separated, decimal integers, coordinates x10000):
--   N/R  id:author:map:x:y:inst:wx:wy:t1:w1:c:t2:w2:ts     new / relayed vestige
--   D/E  id:author:map:x:y:inst:wx:wy:lvl:class:ts         new / relayed death
--   V    id:vote                                           vote (+1 / -1), sent live
--   W    id:vote:ts                                        a voter repeating their own vote
--   Q    map:count:hash                                    "what do you know here?"
-- N, D, V and W must come from their author (sender is authenticated by the server).
-- R and E are relays used by the gossip sync.
--   S  map:count:hash:buckets   sync request; buckets = 16 x 3 hex digits, one
--      fingerprint per bucket of ids, so peers send only what differs.
--   Q  map:count:hash           older sync request (still answered)
--   X  id                       the author erases their own vestige (v1.7.1). Only
--      accepted from the author; older versions ignore it (unknown op).

local ADDON, ns = ...

local PREFIX   = "VESTIGES1"
local CHANNEL  = "VestigesNet"
local SEP      = ":"

ns.PREFIX, ns.CHANNEL = PREFIX, CHANNEL

-------------------------------------------------------------------------------
-- Encoding / decoding (pure functions, unit-tested outside the game)
-------------------------------------------------------------------------------
local function int(v) return math.floor((tonumber(v) or 0) + 0.5) end

function ns.EncodeMessage(e, relay)
    return table.concat({ relay and "R" or "N", e.id, e.author, e.map,
        int(e.x), int(e.y), e.inst, int(e.wx), int(e.wy),
        e.t1, e.w1, e.c or 0, e.t2 or 0, e.w2 or 0, e.ts }, SEP)
end

function ns.EncodeDeath(e, relay)
    return table.concat({ relay and "E" or "D", e.id, e.author, e.map,
        int(e.x), int(e.y), e.inst, int(e.wx), int(e.wy),
        e.lvl, e.class, e.ts }, SEP)
end

local function split(s)
    local out = {}
    for field in (s .. SEP):gmatch("([^" .. SEP .. "]*)" .. SEP) do out[#out + 1] = field end
    return out
end

local function num(v, lo, hi)
    local n = tonumber(v)
    if not n or n ~= math.floor(n) or n < lo or n > hi then return nil end
    return n
end

local function validId(s) return type(s) == "string" and s:match("^[0-9a-z]+$") and #s >= 6 and #s <= 12 end
-- Name-Realm. No "|": it would let a forged name carry WoW display escapes
-- (colors, icons, links) into the popup. No control characters either.
local function validAuthor(s)
    return type(s) == "string" and #s <= 64 and not s:find("[|%c]") and s:match("^[^:%s]+%-[^:%s]+$") ~= nil
end

local COORD, WORLD, BIG = 10000, 100000, 2 ^ 31 - 1
local CLOCK_SLACK = 600   -- seconds a time may be ahead of our server clock

-- When something was created: not in the future, not older than it can live.
local function validTime(v, ttl)
    local now = ns.Now()
    return num(v, now - ttl, now + CLOCK_SLACK)
end

local function decodeCommon(f)
    if not validId(f[2]) or not validAuthor(f[3]) then return nil end
    local e = {
        id = f[2], author = f[3],
        map = num(f[4], 1, 100000),
        x = num(f[5], 0, COORD), y = num(f[6], 0, COORD),
        inst = num(f[7], 0, 100000),
        wx = num(f[8], -WORLD, WORLD), wy = num(f[9], -WORLD, WORLD),
    }
    if not (e.map and e.x and e.y and e.inst and e.wx and e.wy) then return nil end
    return e
end

-- Returns kind, payload  (kind in "msg", "death", "vote", "query") or nil.
function ns.Decode(text)
    if type(text) ~= "string" or #text > 255 then return nil end
    local f = split(text)
    local op = f[1]
    if (op == "N" or op == "R") and #f == 15 then
        local e = decodeCommon(f)
        if not e then return nil end
        e.t1 = num(f[10], 1, #ns.Templates); e.w1 = num(f[11], 1, ns.WORD_MAX)
        e.c  = num(f[12], 0, #ns.Conjunctions)
        e.t2 = num(f[13], 0, #ns.Templates); e.w2 = num(f[14], 0, ns.WORD_MAX)
        e.ts = validTime(f[15], ns.GOOD_TTL)
        if not (e.t1 and e.w1 and e.c and e.t2 and e.w2 and e.ts) then return nil end
        if e.c == 0 then
            if e.t2 ~= 0 or e.w2 ~= 0 then return nil end
        elseif e.t2 == 0 or e.w2 == 0 then
            return nil
        end
        -- unknown words in a future category block read as a stand-in; anything else is refused
        if not ns.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) then return nil end
        e.relayed = (op == "R") or nil
        return "msg", e
    elseif (op == "D" or op == "E") and #f == 12 then
        local e = decodeCommon(f)
        if not e then return nil end
        e.lvl = num(f[10], 1, 200)
        e.class = f[11]:match("^%u+$") and #f[11] <= 16 and f[11] or nil
        e.ts = validTime(f[12], ns.DEATH_TTL)
        if not (e.lvl and e.class and e.ts) then return nil end
        e.relayed = (op == "E") or nil
        return "death", e
    elseif op == "V" and #f == 3 then
        local v = tonumber(f[3])
        if not validId(f[2]) or (v ~= 1 and v ~= -1) then return nil end
        return "vote", { id = f[2], v = v }
    elseif op == "W" and #f == 4 then   -- v1.8.0: a voter repeating their own vote, with its time
        local v, ts = tonumber(f[3]), num(f[4], 1, BIG)
        if not validId(f[2]) or (v ~= 1 and v ~= -1) or not ts or ts > ns.Now() + CLOCK_SLACK then return nil end
        return "vote", { id = f[2], v = v, ts = ts }
    elseif op == "S" and #f == 5 then
        local q = { map = num(f[2], 1, 100000), count = num(f[3], 0, 100000), hash = num(f[4], 0, 16777215) }
        if not (q.map and q.count and q.hash) or not f[5]:match("^" .. ("%x"):rep(48) .. "$") then return nil end
        q.buckets = f[5]
        return "query", q
    elseif op == "X" and #f == 2 then
        if not validId(f[2]) then return nil end
        return "erase", { id = f[2] }
    elseif op == "Q" and #f == 4 then
        local q = { map = num(f[2], 1, 100000), count = num(f[3], 0, 100000), hash = num(f[4], 0, 16777215) }
        if not (q.map and q.count and q.hash) then return nil end
        return "query", q
    end
    return nil
end

-- Order-independent digest of the entries we know on a map.
local function strHash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 16777216 end
    return h
end

-- An entry still on hold (own death or vestige not broadcast yet) never leaves
-- this client, not even through the sync.
-- Our own entry not sent yet. It stays so until it really leaves (FlushOutbox
-- clears e.hold), even if its delay ran out while we were logged off.
function ns.OnHold(e) return e.hold ~= nil end

-- What the sync advertises and relays. Not an entry its author's newer ones replace
-- (e.over, see Store.lua): every client then advertises the same set.
local function shared(e)
    return ns.IsVisible(e) and not e.seed and not ns.OnHold(e) and not e.over
end

function ns.MapDigest(mapID)
    local count, sum = 0, 0
    for id, e in pairs(ns.byMap[mapID] or {}) do
        if shared(e) then
            count = count + 1
            sum = (sum + strHash(id)) % 16777216
        end
    end
    return count, sum
end

-- 16 buckets of ids, one 12-bit fingerprint each: a peer can tell which part
-- of a map differs and send only that, round after round, until both match.
local BUCKETS = 16
local function bucketOf(id) return strHash(id) % BUCKETS end
ns.BucketOf = bucketOf

function ns.BucketDigest(mapID)
    local count, sum = {}, {}
    for b = 0, BUCKETS - 1 do count[b], sum[b] = 0, 0 end
    for id, e in pairs(ns.byMap[mapID] or {}) do
        if shared(e) then
            local b = bucketOf(id)
            count[b] = count[b] + 1
            sum[b] = (sum[b] + strHash(id)) % 16777216
        end
    end
    local out = {}
    for b = 0, BUCKETS - 1 do out[#out + 1] = ("%03x"):format((sum[b] + count[b] * 7919) % 4096) end
    return table.concat(out)
end

-------------------------------------------------------------------------------
-- Transport
-------------------------------------------------------------------------------
local function isTrial()
    return (IsTrialAccount and IsTrialAccount()) or (IsVeteranTrialAccount and IsVeteranTrialAccount()) or false
end
ns.IsTrial = isTrial

local function channelIndex()
    local id = GetChannelName(CHANNEL)
    if id and id > 0 then return id end
    return nil
end

function ns.CanTransmit()
    if IsInInstance() then return false end
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return false end
    return channelIndex() ~= nil
end

function ns.NetReady()
    return ns.CanTransmit()
end

-- Token bucket: stays well under the per-prefix addon message limits.
local BURST, REFILL = 5, 1.2
local tokens, queue, high = BURST, {}, {}
local ticker

local function pump()
    tokens = math.min(BURST, tokens + 0.25 / REFILL)
    while tokens >= 1 and (#high > 0 or #queue > 0) do
        if not ns.CanTransmit() then return end
        local msg = table.remove(high, 1) or table.remove(queue, 1)
        local idx = channelIndex()
        local ok = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", idx)
        if not ok then return end
        tokens = tokens - 1
    end
end

function ns.Send(msg, priority)
    if isTrial() then return false end
    local q = priority and high or queue
    if #q > 200 then table.remove(q, 1) end
    q[#q + 1] = msg
    if not ticker then ticker = C_Timer.NewTicker(0.25, pump) end
    return true
end

function ns.QueueSizes() return #high, #queue end

-------------------------------------------------------------------------------
-- Channel management
-------------------------------------------------------------------------------
local function hideChannelFromChat()
    local remove = ChatFrame_RemoveChannel or (ChatFrameUtil and ChatFrameUtil.RemoveChannel)
    if not remove then return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf then pcall(remove, cf, CHANNEL) end
    end
end

local function joinChannel()
    if channelIndex() then hideChannelFromChat(); return end
    if IsInInstance() then return end
    JoinTemporaryChannel(CHANNEL)
    C_Timer.After(1, hideChannelFromChat)
end

-------------------------------------------------------------------------------
-- Delayed broadcast of what the player creates
-- A death sent the second it happens would show live where a player of the
-- other faction is (PvP servers). Deaths leave 10-15 min later, new vestiges
-- 2-4 min later: by then the player is long gone. The queue is saved, so a
-- logout does not lose it.
-------------------------------------------------------------------------------
ns.OWN_DELAY = { msg = { 120, 240 }, death = { 600, 900 } }

function ns.QueueOwn(e)
    local range = ns.OWN_DELAY[e.kind] or ns.OWN_DELAY.msg
    local delay = range[1] + math.random() * (range[2] - range[1])
    e.hold = ns.Now() + math.floor(delay)
    table.insert(ns.db.outbox, { id = e.id, kind = e.kind, at = e.hold })
    if delay <= 0 then ns.FlushOutbox() end
end

function ns.FlushOutbox()
    if not ns.db or #ns.db.outbox == 0 or not ns.CanTransmit() then return end
    local now, keep = ns.Now(), {}
    for _, item in ipairs(ns.db.outbox) do
        local e = (item.kind == "death" and ns.db.deaths or ns.db.msgs)[item.id]
        if e and item.at <= now then
            e.hold = nil
            -- The save is shared by all your characters: another one's entry leaves as a relay.
            local relay = e.author ~= ns.Me()
            ns.Send(item.kind == "death" and ns.EncodeDeath(e, relay) or ns.EncodeMessage(e, relay), true)
        elseif e then
            keep[#keep + 1] = item
        end
    end
    ns.db.outbox = keep
end

local lastErase = {}   -- [id] = time we last sent X for it
function ns.SendErase(id)
    local now = ns.Now()
    if lastErase[id] and now - lastErase[id] < 60 then return end
    lastErase[id] = now
    ns.Send("X" .. SEP .. id, true)
end

-------------------------------------------------------------------------------
-- Repeating your own votes (v1.8.0)
-- A vote is sent once, live ("V", unchanged so older clients still count it).
-- Players who were offline then never heard it, so each client repeats its own
-- votes ("W", with the vote's time) for the zone it is in: when it arrives
-- there, or when someone else arrives there. Nobody repeats anyone else's
-- vote: the server vouches for the sender, so a vote cannot be forged.
-- At most VOTE_BURST votes per zone every VOTE_COOLDOWN, in the slow queue.
-------------------------------------------------------------------------------
ns.VOTE_BURST, ns.VOTE_COOLDOWN = 12, 1200
local lastVotes = {}      -- [map] = GetTime() we last repeated our votes there

function ns.AnnounceVotes(mapID)
    if not mapID or not ns.CanTransmit() or isTrial() then return 0 end
    local now = GetTime()
    if lastVotes[mapID] and now - lastVotes[mapID] < ns.VOTE_COOLDOWN then return 0 end
    local me, list = ns.Me(), {}
    for id, e in pairs(ns.byMap[mapID] or {}) do
        local v = not e.seed and e.kind == "msg" and ns.db.votes[id] and ns.db.votes[id][me]
        if v then
            local times = ns.db.voteTs[id]
            list[#list + 1] = { id = id, v = v, t = times and times[me] or 1 }
        end
    end
    if #list == 0 then return 0 end
    lastVotes[mapID] = now
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.id < b.id end)
    local n = math.min(ns.VOTE_BURST, #list)
    for i = 1, n do ns.Send(table.concat({ "W", list[i].id, list[i].v, list[i].t }, SEP)) end
    return n
end

local function announceVotesSoon(mapID, lo, hi)
    C_Timer.After(lo + math.random() * (hi - lo), function() ns.AnnounceVotes(mapID) end)
end

-------------------------------------------------------------------------------
-- Gossip sync
-------------------------------------------------------------------------------
local lastQuery = {}      -- [map] = time we last asked
local pending   = {}      -- [map] = { seen = n }  (responses we plan to send)
local seenRelay = {}      -- [map] = count of relays seen recently (suppression)

local QUERY_COOLDOWN = 300
local RESPONSE_SIZE  = 14

local FOLLOWUP_DELAY, FOLLOWUP_MAX = 20, 12
local rounds = {}         -- [map] = follow-up rounds in the current exchange

function ns.RequestSync(manual, followup)
    local pos = ns.GetPlayerPos and ns.GetPlayerPos()
    if not pos or not ns.CanTransmit() then
        if manual then ns.Print(ns.L.NET_OFF) end
        return
    end
    local now = GetTime()
    if not manual and not followup and lastQuery[pos.map] and now - lastQuery[pos.map] < QUERY_COOLDOWN then return end
    lastQuery[pos.map] = now
    rounds[pos.map] = followup and (rounds[pos.map] or 0) + 1 or 0
    local count, hash = ns.MapDigest(pos.map)
    ns.Send(table.concat({ "S", pos.map, count, hash, ns.BucketDigest(pos.map) }, SEP))
    if not followup then announceVotesSoon(pos.map, 8, 20) end
    if manual then ns.PrintStats() end
    -- Ask again while we keep learning: each round brings a new slice, until
    -- our buckets match (nobody answers) or we stop making progress.
    local map, before = pos.map, count
    C_Timer.After(FOLLOWUP_DELAY, function()
        local after = ns.MapDigest(map)
        if after > before and (rounds[map] or 0) < FOLLOWUP_MAX then ns.RequestSync(false, true) end
    end)
end

local sentAt = {}         -- [id] = GetTime() we last relayed it (rotation)
local RECENT = 600

-- Entries in the buckets that differ, never-sent-lately first, vestiges and
-- deaths interleaved (2:1) so deaths are not stuck at the end of the queue.
local function pickForResponse(mapID, theirBuckets)
    local mine = theirBuckets and ns.BucketDigest(mapID)
    local differs = {}
    for b = 0, BUCKETS - 1 do
        differs[b] = not mine or mine:sub(b * 3 + 1, b * 3 + 3) ~= theirBuckets:sub(b * 3 + 1, b * 3 + 3)
    end
    local now = GetTime()
    local msgs, deaths = {}, {}
    for id, e in pairs(ns.byMap[mapID] or {}) do
        if shared(e) and differs[bucketOf(id)] then
            local list = e.kind == "msg" and msgs or deaths
            list[#list + 1] = e
        end
    end
    local function order(a, b)
        local ra = sentAt[a.id] and now - sentAt[a.id] < RECENT or false
        local rb = sentAt[b.id] and now - sentAt[b.id] < RECENT or false
        if ra ~= rb then return rb end                       -- not sent lately first
        local sa, sb = a.score or 0, b.score or 0
        if sa ~= sb then return sa > sb end
        if a.ts ~= b.ts then return a.ts > b.ts end
        return a.id < b.id
    end
    table.sort(msgs, order); table.sort(deaths, order)
    local list, i, j = {}, 1, 1
    while i <= #msgs or j <= #deaths do
        for _ = 1, 2 do if i <= #msgs then list[#list + 1] = msgs[i]; i = i + 1 end end
        if j <= #deaths then list[#list + 1] = deaths[j]; j = j + 1 end
    end
    return list
end
ns.PickForResponse = pickForResponse   -- for the tests

local function answerQuery(q, sender)
    -- Someone arrived in our zone: they may lack our votes, whatever the digest says.
    local pos = ns.GetPlayerPos and ns.GetPlayerPos()
    if pos and pos.map == q.map then announceVotesSoon(q.map, 4, 12) end
    local count, hash = ns.MapDigest(q.map)
    if count == 0 or hash == q.hash then return end
    if q.buckets and q.buckets == ns.BucketDigest(q.map) then return end
    if pending[q.map] then return end
    pending[q.map] = { seen = 0, from = sender }   -- the requester's own traffic never silences us
    seenRelay[q.map] = 0
    -- Random delay; peers that see others already answering stay quiet.
    C_Timer.After(1.5 + math.random() * 5, function()
        local p = pending[q.map]
        pending[q.map] = nil
        if not p or (seenRelay[q.map] or 0) >= 4 then return end
        local list = pickForResponse(q.map, q.buckets)
        local now = GetTime()
        for i = 1, math.min(RESPONSE_SIZE, #list) do
            local e = list[i]
            sentAt[e.id] = now
            ns.Send(e.kind == "msg" and ns.EncodeMessage(e, true) or ns.EncodeDeath(e, true))
        end
    end)
end

-------------------------------------------------------------------------------
-- Receiving
-------------------------------------------------------------------------------
function ns.HandleIncoming(text, sender)
    local kind, p = ns.Decode(text)
    if not kind then return end
    sender = ns.FullName(sender)
    if not sender or sender == ns.Me() then return end

    if kind == "msg" or kind == "death" then
        local live = not p.relayed
        if live and p.author ~= sender then return end   -- anti-spoof
        local waiting = pending[p.map]
        if p.relayed and seenRelay[p.map] and not (waiting and waiting.from == sender) then
            seenRelay[p.map] = seenRelay[p.map] + 1
        end
        -- Someone still spreads a vestige we erased: tell them again (rate-limited).
        if kind == "msg" and p.author == ns.Me() and ns.IsErased(p.id) then ns.SendErase(p.id) end
        -- Anyone can put any name on a relay: only what its author sends is proven theirs.
        p.relayed = p.author ~= sender or nil
        local fresh
        if kind == "msg" then fresh = ns.AddMessage(p) else fresh = ns.AddDeath(p) end
        if fresh and live then ns.Fire("NEW_REMOTE", p) end
    elseif kind == "erase" then
        ns.ApplyErase(p.id, sender)
    elseif kind == "vote" then
        ns.ApplyVote(p.id, sender, p.v, p.ts)   -- live "V": no time, so now
    elseif kind == "query" then
        answerQuery(p, sender)
    end
end

-------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------
ns.On("PLAYER_LOGIN", function()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end)

ns.On("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX or channel ~= "CHANNEL" then return end
    if ns.IsSecret(text) or ns.IsSecret(sender) then return end
    ns.HandleIncoming(text, sender)
end)

ns.On("PLAYER_ENTERING_WORLD", function()
    -- Join late so we never steal a low channel number from General/Trade.
    C_Timer.After(12, joinChannel)
    C_Timer.After(20 + math.random() * 10, function() ns.RequestSync(false) end)
    if not ns.outboxTicker then ns.outboxTicker = C_Timer.NewTicker(5, ns.FlushOutbox) end
end)

ns.On("ZONE_CHANGED_NEW_AREA", function()
    C_Timer.After(1, joinChannel)
    C_Timer.After(6 + math.random() * 8, function() ns.RequestSync(false) end)
end)
