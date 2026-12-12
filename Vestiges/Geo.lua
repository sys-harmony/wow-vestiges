-- Vestiges - Geo: map geometry and the spatial index of vestiges

local ADDON, ns = ...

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

ns.IndexAdd, ns.IndexRemove = indexAdd, indexRemove -- Store.lua
