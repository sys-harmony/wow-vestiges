-- Vestiges Atelier - Atelier: the founder's workshop, a development tool never published
--
--   /vga                 graver un vestige du Gardien là où tu te trouves
--   /vga list            lister les vestiges      /vga check      rapport qualité
--   /vga go N            point de navigation      /vga next       vestige suivant
--   /vga move [N]        amener le vestige N (ou le plus proche) sous tes pieds
--   /vga del N           supprimer le vestige N   /vga undo       annuler la dernière action
--   /vga export          fenêtre avec Seeds.lua complet, prêt à coller
--   /vga corrections     fenêtre avec tools/corrections.txt (lu par le générateur)
--
-- Les identifiants sont stables (s00001, s00002...) et jamais réutilisés : un nouvel
-- export ne casse jamais les votes déjà donnés par les joueurs.

local ADDON = ...
local API
local DB

local MIN_SPACING = 40      -- mètres : en dessous, /vga check signale les vestiges trop proches
local MAX_PER_ZONE = 12     -- au-delà, une carte paraît surchargée

local function P(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    print("|cff66ccffAtelier|r " .. msg)
end

local function round(v) return math.floor(v + 0.5) end

local function zoneName(map)
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or ("carte " .. tostring(map))
end

local function phrase(s)
    return API.RenderPhrase(s.t1, s.w1, s.c or 0, s.t2 or 0, s.w2 or 0) or "?"
end

local function seedIdNumber(id) return tonumber(id:match("^s(%d+)$")) or 0 end

-------------------------------------------------------------------------------
-- Storage
-------------------------------------------------------------------------------
local FIELDS = { "id", "map", "x", "y", "inst", "wx", "wy", "t1", "w1", "c", "t2", "w2" }

local function copySeed(s)
    local o = {}
    for _, k in ipairs(FIELDS) do o[k] = s[k] end
    o.zone = s.zone
    return o
end

local function init()
    VestigesAtelierDB = VestigesAtelierDB or {}
    DB = VestigesAtelierDB
    DB.seeds = DB.seeds or {}
    DB.nextId = DB.nextId or 1
    DB.tour = DB.tour or 0
    DB.moved = DB.moved or {}      -- id -> true : position corrigée sur place
    DB.removed = DB.removed or {}  -- id -> true : vestige du générateur supprimé
    DB.added = DB.added or {}      -- id -> true : vestige créé dans l'Atelier
    local shipped = API.ShippedSeeds()
    local retired = API.RetiredSeeds and API.RetiredSeeds() or {}

    -- La liste est reconstruite à chaque connexion : le pack livré fait foi, et
    -- seules tes modifications (déplacements, suppressions, ajouts) s'y ajoutent.
    -- Ainsi une nouvelle version de l'addon n'est jamais masquée par une vieille copie.
    local old, shippedIds = {}, {}
    for _, s in ipairs(DB.seeds) do old[s.id] = s end
    for _, s in ipairs(shipped) do shippedIds[s.id] = true end
    DB.seeds = {}
    for _, s in ipairs(shipped) do
        if not DB.removed[s.id] then
            local c = copySeed(s)
            local o = old[s.id]
            if DB.moved[s.id] and o then
                c.x, c.y, c.inst, c.wx, c.wy = o.x, o.y, o.inst, o.wx, o.wy
            end
            c.zone = zoneName(c.map)
            table.insert(DB.seeds, c)
        end
    end
    local extra = {}
    for id, o in pairs(old) do
        if retired[id] then
            -- Vestige du Gardien retiré du pack : ce n'est pas un ajout de l'Atelier.
            DB.added[id], DB.moved[id], DB.removed[id] = nil, nil, nil
        elseif shippedIds[id] then
            DB.added[id] = nil            -- désormais livré dans le pack
        elseif not DB.removed[id] then
            DB.added[id] = true           -- vestige créé ici (anciennes versions : sans marque)
            extra[#extra + 1] = o
        end
    end
    table.sort(extra, function(a, b) return a.id < b.id end)
    for _, o in ipairs(extra) do table.insert(DB.seeds, o) end
    -- Ne jamais réutiliser un identifiant, même après une réinstallation.
    for _, s in ipairs(DB.seeds) do DB.nextId = math.max(DB.nextId, seedIdNumber(s.id) + 1) end
    for _, s in ipairs(shipped) do DB.nextId = math.max(DB.nextId, seedIdNumber(s.id) + 1) end

    -- Aperçu en direct : ce que tu places est ce que les joueurs verront.
    for _, s in ipairs(DB.seeds) do API.AddSeed(s) end
end

-------------------------------------------------------------------------------
-- Engraving
-------------------------------------------------------------------------------
local function canPlace()
    if not API.GetPlayerPos() then return false, "Position inconnue (instance ?)." end
    return true
end

local function nearestSeed(pos, exceptId)
    local best, bestD
    for i, s in ipairs(DB.seeds) do
        if s.id ~= exceptId then
            local d = API.Distance(s, pos)
            if d and (not bestD or d < bestD) then best, bestD = i, d end
        end
    end
    return best, bestD
end

-- Historique de la session (pour /vga undo)
local HIST = {}
local function push(action) HIST[#HIST + 1] = action end

local function place(t1, w1, c, t2, w2)
    local pos = API.GetPlayerPos()
    if not pos then P("Impossible ici."); return false end
    local s = {
        id = ("s%05d"):format(DB.nextId),
        map = pos.map, x = round(pos.x), y = round(pos.y), inst = pos.inst,
        wx = round(pos.wx), wy = round(pos.wy),
        t1 = t1, w1 = w1, c = c or 0, t2 = t2 or 0, w2 = w2 or 0,
        zone = zoneName(pos.map),
    }
    if not API.ValidSeed(s) then P("Vestige invalide."); return false end
    DB.nextId = DB.nextId + 1
    table.insert(DB.seeds, s)
    DB.added[s.id] = true
    API.AddSeed(s)
    push({ kind = "place", id = s.id })
    P("#%d |cffffffff%s|r — %s (%.1f, %.1f)", #DB.seeds, phrase(s), s.zone, s.x / 100, s.y / 100)
    local n, d = nearestSeed(pos, s.id)
    if n and d < MIN_SPACING then
        P("|cffffaa00Attention :|r le vestige #%d n'est qu'à %d m.", n, round(d))
    end
    return true
end

local function indexOfId(id)
    for i, s in ipairs(DB.seeds) do if s.id == id then return i end end
end

-- "12" (numéro de /vga list) ou "s00012" (identifiant stable, ne change jamais)
local function resolve(arg)
    if not arg or arg == "" then return nil end
    local id = arg:lower():match("^s%d%d%d%d%d$")
    if id then return indexOfId(id) or -1 end
    return tonumber(arg)
end

local function delete(i, silent)
    local s = DB.seeds[i]
    if not s then P("Aucun vestige #%s.", tostring(i)); return end
    table.remove(DB.seeds, i)
    API.RemoveSeed(s.id)
    local wasAdded, wasMoved = DB.added[s.id], DB.moved[s.id]
    if wasAdded then DB.added[s.id] = nil else DB.removed[s.id] = true end
    if not silent then
        push({ kind = "delete", seed = s, index = i, wasAdded = wasAdded, wasMoved = wasMoved })
        P("Supprimé #%d : %s (|cffffffff/vga undo|r pour le rétablir)", i, phrase(s))
    end
end

-- Déplacer : le vestige vient se poser sous tes pieds, en une seule étape.
-- Il garde son identifiant et sa phrase : les votes et découvertes restent valables.
local MOVE_MAX = 300   -- yards : au-delà, c'est sans doute une erreur de numéro

local function nearestOnMap(pos)
    local best, bestD
    for i, s in ipairs(DB.seeds) do
        if s.map == pos.map then
            local d = API.Distance(s, pos)
            if d and (not bestD or d < bestD) then best, bestD = i, d end
        end
    end
    return best, bestD
end

local function move(i)
    local pos = API.GetPlayerPos()
    if not pos then P("Position inconnue (instance ?)."); return end
    local d
    if not i then
        i, d = nearestOnMap(pos)
        if not i then P("Aucun vestige sur cette carte."); return end
    end
    local s = DB.seeds[i]
    if not s then P("Aucun vestige #%s.", tostring(i)); return end
    if s.map ~= pos.map then
        P("Le vestige #%d est sur une autre carte (%s).", i, s.zone or zoneName(s.map)); return
    end
    d = d or API.Distance(s, pos)
    if d and d > MOVE_MAX then
        P("|cffffaa00Trop loin :|r le vestige #%d est à %d m (maximum %d m). Vérifie le numéro.", i, round(d), MOVE_MAX)
        return
    end
    local old = copySeed(s)
    old.zone = s.zone
    local new = copySeed(s)
    new.zone = s.zone
    new.x, new.y = round(pos.x), round(pos.y)
    new.inst, new.wx, new.wy = nil, nil, nil   -- position de carte uniquement, comme le générateur
    if not API.ValidSeed(new) then P("Position invalide."); return end
    DB.seeds[i] = new
    API.RemoveSeed(s.id)
    API.AddSeed(new)
    local wasMoved = DB.moved[s.id]
    if not DB.added[s.id] then DB.moved[s.id] = true end
    push({ kind = "move", id = s.id, old = old, wasMoved = wasMoved })
    P("Vestige #%d déplacé de %d m : %s (%.2f, %.2f). |cffffffff/vga undo|r pour revenir.",
        i, round(d or 0), phrase(new), new.x / 100, new.y / 100)
end

local function undo()
    local a = table.remove(HIST)
    if not a then P("Rien à annuler."); return end
    if a.kind == "place" then
        local i = indexOfId(a.id)
        if i then delete(i, true) end
        DB.added[a.id] = nil   -- jamais exporté : l'identifiant reste brûlé
        P("Annulé : gravure %s.", a.id)
    elseif a.kind == "move" then
        local i = indexOfId(a.id)
        if i then
            DB.seeds[i] = a.old
            API.RemoveSeed(a.id)
            API.AddSeed(a.old)
        end
        DB.moved[a.id] = a.wasMoved
        P("Annulé : déplacement de %s.", a.id)
    elseif a.kind == "delete" then
        table.insert(DB.seeds, math.min(a.index, #DB.seeds + 1), a.seed)
        API.AddSeed(a.seed)
        DB.removed[a.seed.id] = nil
        DB.added[a.seed.id] = a.wasAdded
        P("Annulé : suppression de %s.", a.seed.id)
    end
end

-------------------------------------------------------------------------------
-- Tour (waypoints to re-visit every seed)
-------------------------------------------------------------------------------
local function goTo(i)
    local s = DB.seeds[i]
    if not s then P("Aucun vestige #%s.", tostring(i)); return end
    DB.tour = i
    if C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(s.map) and UiMapPoint then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(s.map, s.x / 10000, s.y / 10000))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end
    P("Cap sur #%d/%d : %s — %s (%.1f, %.1f)", i, #DB.seeds, phrase(s), s.zone or zoneName(s.map), s.x / 100, s.y / 100)
end

-------------------------------------------------------------------------------
-- Quality report
-------------------------------------------------------------------------------
local function check()
    local perZone, issues = {}, 0
    for i, s in ipairs(DB.seeds) do
        local z = s.zone or zoneName(s.map)
        perZone[z] = (perZone[z] or 0) + 1
        if not API.ValidSeed(s) then
            P("|cffff5555#%d invalide|r (phrase ou coordonnées).", i); issues = issues + 1
        end
        for j = i + 1, #DB.seeds do
            local o = DB.seeds[j]
            local d = API.Distance(s, o)
            if d then
                if d < MIN_SPACING then
                    P("|cffffaa00#%d et #%d trop proches|r (%d m).", i, j, round(d)); issues = issues + 1
                end
            end
            if o.t1 == s.t1 and o.w1 == s.w1 and o.c == s.c and o.t2 == s.t2 and o.w2 == s.w2 then
                P("|cffffaa00#%d et #%d identiques|r : %s", i, j, phrase(s)); issues = issues + 1
            end
        end
    end
    for z, n in pairs(perZone) do
        local warn = n > MAX_PER_ZONE and (" |cffffaa00(plus de %d)|r"):format(MAX_PER_ZONE) or ""
        P("%s : %d vestige(s)%s", z, n, warn)
        if n > MAX_PER_ZONE then issues = issues + 1 end
    end
    P(issues == 0 and "|cff55ff55Aucun problème. Prêt à exporter.|r" or ("%d point(s) à revoir."):format(issues))
    return issues
end

-------------------------------------------------------------------------------
-- Export
-------------------------------------------------------------------------------
local function sanitize(text) return (text:gsub("[\r\n]", " "):gsub("%]%]", "] ]")) end

function VestigesAtelier_BuildExport(version)
    version = version or (GetServerTime and GetServerTime()) or time()
    local lines = {
        "-- Vestiges - Seeds: the Keeper's vestiges",
        "-- Généré par Vestiges_Atelier (/vga export). Ne pas modifier à la main :",
        "-- réexporter depuis l'Atelier.",
        "local ADDON, ns = ...",
        ("ns.SEED_VERSION = %d"):format(version),
        "ns.SEEDS = {",
    }
    for _, s in ipairs(DB.seeds) do
        if API.ValidSeed(s) and not s.wx then
            lines[#lines + 1] = ("    { id = %q, map = %d, x = %d, y = %d, t1 = %d, w1 = %d, c = %d, t2 = %d, w2 = %d }, -- %s: %s")
                :format(s.id, s.map, s.x, s.y, s.t1, s.w1, s.c or 0, s.t2 or 0, s.w2 or 0,
                    sanitize(s.zone or zoneName(s.map)), sanitize(phrase(s)))
        elseif API.ValidSeed(s) then lines[#lines + 1] = ("    { id = %q, map = %d, x = %d, y = %d, inst = %d, wx = %d, wy = %d, t1 = %d, w1 = %d, c = %d, t2 = %d, w2 = %d }, -- %s: %s")
            :format(s.id, s.map, s.x, s.y, s.inst, s.wx, s.wy, s.t1, s.w1, s.c or 0, s.t2 or 0, s.w2 or 0,
                sanitize(s.zone or zoneName(s.map)), sanitize(phrase(s)))
        end
    end
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n") .. "\n"
end

-- Corrections lues par tools/gen_seeds.py : ainsi, relancer le générateur
-- ne perd jamais ce qui a été fait ici (déplacements, retraits, ajouts).
function VestigesAtelier_BuildCorrections()
    local lines = {
        "# Corrections de l'Atelier, lues par tools/gen_seeds.py.",
        "# Colle ce texte dans tools/corrections.txt (il remplace le contenu). Ne pas retoucher à la main.",
        "#   deplace ID X Y            nouvelle position (centièmes de pour cent de la carte)",
        "#   retire ID                 vestige supprimé",
        "#   ajout ID CARTE X Y T1 W1 C T2 W2   vestige créé dans l'Atelier",
    }
    local removed = {}
    for id in pairs(DB.removed) do removed[#removed + 1] = id end
    table.sort(removed)
    local seeds = {}
    for _, s in ipairs(DB.seeds) do seeds[#seeds + 1] = s end
    table.sort(seeds, function(a, b) return a.id < b.id end)
    for _, s in ipairs(seeds) do
        local tag = ("# %s : %s"):format(sanitize(s.zone or zoneName(s.map)), sanitize(phrase(s)))
        if DB.added[s.id] and API.ValidSeed(s) then
            lines[#lines + 1] = ("ajout %s %d %d %d %d %d %d %d %d   %s"):format(
                s.id, s.map, s.x, s.y, s.t1, s.w1, s.c or 0, s.t2 or 0, s.w2 or 0, tag)
        elseif DB.moved[s.id] then
            lines[#lines + 1] = ("deplace %s %d %d   %s"):format(s.id, s.x, s.y, tag)
        end
    end
    for _, id in ipairs(removed) do lines[#lines + 1] = "retire " .. id end
    return table.concat(lines, "\n") .. "\n"
end

local exportFrame
local function showText(title, text)
    if not exportFrame then
        local f = CreateFrame("Frame", "VestigesAtelierExport", UIParent, "BasicFrameTemplateWithInset")
        f:SetSize(640, 440)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true); f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        tinsert(UISpecialFrames, "VestigesAtelierExport")
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.title:SetPoint("TOP", 0, -5)
        f.title:SetText("Ctrl+A puis Ctrl+C")
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetMaxLetters(0)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(580)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit)
        f.edit = edit
        exportFrame = f
    end
    exportFrame.title:SetText(title)
    exportFrame.edit:SetText(text)
    exportFrame:Show()
    exportFrame.edit:SetFocus()
    exportFrame.edit:HighlightText()
end

local function showExport()
    if check() > 0 then P("Export quand même : corrige si possible avant la publication.") end
    showText("Seeds.lua — Ctrl+A puis Ctrl+C", VestigesAtelier_BuildExport())
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
local HELP = "/vga · list · check · go N · next · move [N] · del N · undo · export · corrections   (N = numéro ou identifiant, ex. s00001)"

SLASH_VESTIGESATELIER1 = "/vga"
SlashCmdList.VESTIGESATELIER = function(input)
    if not DB then return end
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    local n = resolve(arg)
    if n == -1 then P("Aucun vestige %s.", arg); return end
    if cmd == "" then
        API.OpenComposer({ handler = place, canEngrave = canPlace, title = "Atelier — vestige du Gardien" })
    elseif cmd == "list" then
        if #DB.seeds == 0 then P("Aucun vestige du Gardien pour l'instant.") end
        for i, s in ipairs(DB.seeds) do
            P("#%d [%s] %s — %s (%.1f, %.1f)", i, s.id, phrase(s), s.zone or zoneName(s.map), s.x / 100, s.y / 100)
        end
    elseif cmd == "check" then
        check()
    elseif cmd == "go" then
        goTo(n or DB.tour)
    elseif cmd == "next" then
        if #DB.seeds > 0 then goTo((DB.tour % #DB.seeds) + 1) end
    elseif cmd == "move" then
        move(n)
    elseif cmd == "del" then
        delete(n)
    elseif cmd == "undo" then
        undo()
    elseif cmd == "export" then
        showExport()
    elseif cmd == "corrections" then
        showText("tools/corrections.txt — Ctrl+A puis Ctrl+C", VestigesAtelier_BuildCorrections())
    else
        P(HELP)
    end
end

-------------------------------------------------------------------------------
-- Bootstrap
-------------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    API = VestigesAPI
    if not API then P("|cffff5555Vestiges est introuvable.|r"); return end
    init()
    P("Prêt — %d vestige(s) du Gardien. %s", #DB.seeds, HELP)
end)
