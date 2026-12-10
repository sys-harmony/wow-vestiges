-- Vestiges - Public API
-- A small, stable surface for companion addons (Vestiges_Atelier).
-- Everything else in the addon stays private.

local _, ns = ...

VestigesAPI = {
    version = 1,

    -- Current position in the open world, or nil (instance, unknown map...).
    -- { map, x, y (0..10000), inst, wx, wy (yards) }
    GetPlayerPos = function() return ns.GetPlayerPos() end,

    -- Distance in yards between two positions/seeds (map geometry on the same
    -- map, world coordinates otherwise), or nil if they can't be compared.
    Distance = function(a, b)
        local d = ns.MapDistance(a, b)
        if d then return d end
        if a.wx and b.wx and a.inst == b.inst then
            return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
        end
        return nil
    end,

    RenderPhrase = function(t1, w1, c, t2, w2) return ns.RenderPhrase(t1, w1, c, t2, w2) end,

    -- Opens the composer with an optional custom handler (see ns.OpenComposer).
    OpenComposer = function(opts) ns.OpenComposer(opts) end,

    -- Live preview of seeds (not saved: seeds ship through Seeds.lua).
    ValidSeed  = function(s) return ns.ValidSeed(s) end,
    AddSeed    = function(s) return ns.AddSeed(s) end,
    RemoveSeed = function(id) return ns.RemoveSeed(id) end,
    -- Copies of the valid seeds shipped in Seeds.lua (for the Atelier to edit).
    RetiredSeeds = function()
        local out = {}
        for id, v in pairs(ns.SEEDS_RETIRED or {}) do
            if v == true and type(id) == "string" then out[id] = true end
        end
        return out
    end,
    ShippedSeeds = function()
        local out = {}
        for _, s in ipairs(ns.SEEDS or {}) do
            if ns.ValidSeed(s) then
                local c = {}
                for k, v in pairs(s) do c[k] = v end
                out[#out + 1] = c
            end
        end
        return out
    end,
}
