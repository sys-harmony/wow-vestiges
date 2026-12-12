-- Vestiges - Locales: the phrase book and the interface texts
-- IMPORTANT (protocol): messages travel as numeric indices into the tables
-- below, and every client renders them in its own language. These tables are
-- therefore APPEND-ONLY: never reorder, never delete, only add at the end.
-- Free text is never transmitted, which keeps the network tiny and abuse-free.

local ADDON, ns = ...

local LOCALE = GetLocale and GetLocale() or "enUS"
local isFR = (LOCALE == "frFR")
ns.isFR = isFR
-- Other languages (Translations.lua) override the English texts below.
ns.lang = ({ frFR = "fr", deDE = "de", esES = "es", esMX = "es", itIT = "it",
             ptBR = "pt", ptPT = "pt", ruRU = "ru", koKR = "ko", zhTW = "zhTW" })[LOCALE] or "en"

local function T(fr, en) return isFR and fr or en end

-------------------------------------------------------------------------------
-- UI strings
-------------------------------------------------------------------------------
ns.L = {
    ADDON           = "Vestiges",
    ENGRAVED_HERE   = T("Un vestige est gravé ici", "A vestige is engraved here"),
    BY              = T("Gravé par %s, %s", "Engraved by %s, %s"),
    APPRAISE        = T("Approuver", "Appraise"),
    DISPARAGE       = T("Réprouver", "Disparage"),
    APPRAISED       = T("Vous avez approuvé ce vestige.", "You appraised this vestige."),
    DISPARAGED      = T("Vous avez réprouvé ce vestige.", "You disparaged this vestige."),
    COMPOSE_TITLE   = T("Graver un vestige", "Engrave a vestige"),
    TEMPLATE        = T("Formule", "Template"),
    WORD            = T("Mot", "Word"),
    CONJ            = T("Liaison (facultatif)", "Conjunction (optional)"),
    NONE            = T("— aucune —", "— none —"),
    ENGRAVE         = T("Graver ici", "Engrave here"),
    CANCEL          = T("Annuler", "Cancel"),
    ENGRAVED_OK     = T("Vestige gravé. Les autres voyageurs le découvriront.", "Vestige engraved. Other travelers will find it."),
    CANT_HERE       = T("Impossible de graver ici (instance, combat ou position inconnue).", "You cannot engrave here (instance, combat or unknown position)."),
    TRIAL           = T("Les comptes d'essai peuvent lire les vestiges mais pas en graver.", "Trial accounts can read vestiges but not engrave them."),
    LIMIT           = T("Limite atteinte : votre plus ancien vestige s'est effacé.", "Limit reached: your oldest vestige has faded."),
    COMPASS         = T("Vestige à %d m", "Vestige %d yd away"),
    MASS_GRAVE      = T("Fosse commune : %d aventuriers sont tombés ici.", "Mass grave: %d adventurers fell here."),
    DEATH_TIP       = T("%s (niv. %d) est tombé ici", "%s (lvl %d) fell here"),
    SCORE           = T("Réputation : %+d", "Reputation: %+d"),
    STATS           = T("%d vestiges (+%d du Gardien) et %d tombes connus. Réseau : %s.", "%d vestiges (+%d from the Keeper) and %d graves known. Network: %s."),
    SENSED          = T("Vous sentez la présence d'un vestige…", "You sense a vestige nearby..."),
    NEW_VESTIGE     = T("Nouveau vestige découvert", "New vestige discovered"),
    DISCOVERED_COUNT = T("Vestiges découverts : %d", "Vestiges discovered: %d"),
    UNDISCOVERED    = T("Vestige non découvert", "Undiscovered vestige"),
    UNDISCOVERED_HINT = T("Allez sur place pour le lire.", "Go there to read it."),
    BY_SEED         = T("Laissé par le Gardien des Vestiges", "Left by the Keeper of Vestiges"),
    NET_ON          = T("connecté", "connected"),
    NET_OFF         = T("hors ligne (instance ou canal indisponible)", "offline (instance or channel unavailable)"),
    TOGGLED         = T("%s : %s", "%s: %s"),
    ON              = T("activé", "on"),
    OFF             = T("désactivé", "off"),
    HELP = T(
        "/vg : graver un vestige · /vg stats · /vg sync · /vg detector · /vg deaths · /vg popups · /vg minimap · /vg mine · /vg delete · /vg hidden · /vg unhide · /vg purge · /vg where · /vg demo [keeper]",
        "/vg: engrave a vestige · /vg stats · /vg sync · /vg detector · /vg deaths · /vg popups · /vg minimap · /vg mine · /vg delete · /vg hidden · /vg unhide · /vg purge · /vg where · /vg demo [keeper]"),
    LABEL_COMPASS   = T("Détecteur", "Detector"),
    LABEL_DEATHS    = T("Tombes", "Graves"),
    LABEL_POPUPS    = T("Fenêtres de découverte", "Discovery popups"),
    LABEL_DEBUG     = T("Diagnostic", "Debug"),
    LABEL_MINIMAP   = T("Icône de la minicarte", "Minimap icon"),
    MINIMAP_TIP     = T("Clic gauche : graver un vestige\nClic droit : statistiques\nGlisser : déplacer l'icône\n/vg minimap : masquer l'icône",
                        "Left-click: engrave a vestige\nRight-click: statistics\nDrag: move the icon\n/vg minimap: hide the icon"),
    AGO_MIN         = T("il y a %d min", "%d min ago"),
    AGO_HOUR        = T("il y a %d h", "%d h ago"),
    AGO_DAY         = T("il y a %d j", "%d d ago"),
    HIDE_LINK       = T("Ne plus afficher ce vestige", "Don't show this vestige again"),
    HIDDEN_UNDO     = T("Vestige masqué · Annuler", "Vestige hidden · Undo"),
    HIDDEN_MAP      = T("Masqué · clic droit pour le réafficher", "Hidden · right-click to show it again"),
    UNHIDDEN        = T("Vestige réaffiché : %s", "Vestige shown again: %s"),
    UNHIDDEN_ALL    = T("%d vestiges réaffichés.", "%d vestiges shown again."),
    NONE_HIDDEN     = T("Aucun vestige masqué.", "No hidden vestiges."),
    HIDDEN_LIST     = T("%d vestige(s) masqué(s). /vg unhide réaffiche le dernier (/vg unhide 3 : le n° 3), /vg unhide all : tous. Clic droit sur la carte du monde pour en choisir un.",
                        "%d hidden vestige(s). /vg unhide shows the last one again (/vg unhide 3: number 3), /vg unhide all: all of them. Right-click one on the world map to pick it."),
    MINE_NONE       = T("Vous n'avez aucun vestige actif.", "You have no active vestiges."),
    MINE_PENDING    = T("pas encore envoyé", "not sent yet"),
    ERASE_HOW       = T("/vg delete N efface pour tous le vestige n° N de cette liste (/vg delete seul : le vôtre le plus proche, à moins de 30 m).",
                        "/vg delete N erases vestige number N of this list for everyone (/vg delete alone: your nearest one, within 30 yd)."),
    ERASE_CONFIRM   = T("Effacer ce vestige pour tous les joueurs ?\n\n« %s »\n\nC'est définitif.", "Erase this vestige for every player?\n\n\"%s\"\n\nThis cannot be undone."),
    ERASED_LOCAL    = T("Vestige effacé avant son envoi : personne ne l'a vu.", "Vestige erased before it was sent: nobody saw it."),
    ERASED_NET      = T("Vestige effacé. Les joueurs connectés le perdent tout de suite, les autres au fil des synchronisations.",
                        "Vestige erased. Players online lose it at once, the others as they sync."),
    COMPARTMENT_TIP = T("Clic : graver un vestige\nMaj-clic : statistiques", "Click: engrave a vestige\nShift-click: statistics"),
}

-------------------------------------------------------------------------------
-- Phrase book (APPEND-ONLY)
-------------------------------------------------------------------------------
ns.Templates = {
    T("%s en vue",                 "%s ahead"),               -- 1
    T("Pas de %s en vue",          "No %s ahead"),            -- 2
    T("Gare à : %s",               "Be wary of %s"),          -- 3
    T("Essayez : %s",              "Try %s"),                 -- 4
    T("Peut-être : %s ?",          "Could this be %s?"),      -- 5
    T("Si seulement j'avais : %s…", "If only I had %s..."),   -- 6
    T("Visions de : %s…",          "Visions of %s..."),       -- 7
    T("L'heure de : %s",           "Time for %s"),            -- 8
    T("%s !",                      "%s!"),                    -- 9
    T("%s ?",                      "%s?"),                    -- 10
    T("Gloire à : %s",             "Praise the %s"),          -- 11
    T("Cherchez : %s",             "Seek %s"),                -- 12
    T("Probablement : %s",         "Likely %s"),              -- 13
    T("Ah… %s",                    "Ahh, %s..."),             -- 14
    T("Ici reposait : %s",         "Here lay %s"),            -- 15
}

ns.Conjunctions = {
    T("et puis",     "and then"),     -- 1
    T("mais",        "but"),          -- 2
    T("donc",        "therefore"),    -- 3
    T("ou bien",     "or"),           -- 4
    T("cependant",   "however"),      -- 5
    T("à plus forte raison", "all the more"), -- 6
    T("en somme",    "in short"),     -- 7
    T("sauf",        "except"),       -- 8
    T("au fait",     "by the way"),   -- 9
    T("et pourtant", "and yet"),      -- 10
}

ns.Categories = {
    T("Créatures", "Creatures"),      -- 1
    T("Gens", "People"),              -- 2
    T("Objets", "Things"),            -- 3
    T("Tactiques", "Tactics"),        -- 4
    T("Lieux & situations", "Places & situations"), -- 5
    T("Concepts", "Concepts"),        -- 6
}

-- { category, fr, en }  (APPEND-ONLY)
local RAW_WORDS = {
    {1, "ennemi", "enemy"}, {1, "monstre", "monster"}, {1, "murloc", "murloc"},
    {1, "Défias", "Defias"}, {1, "kobold", "kobold"}, {1, "gnoll", "gnoll"},
    {1, "raptor", "raptor"}, {1, "araignée", "spider"}, {1, "ennemi élite", "elite enemy"},
    {1, "ennemi rare", "rare enemy"}, {1, "patrouille", "patrol"}, {1, "embuscade", "ambush"},
    {1, "gardien", "guardian"}, {1, "boss", "boss"}, {1, "meute", "pack"},
    {2, "aventurier", "adventurer"}, {2, "ami", "friend"}, {2, "héros", "hero"},
    {2, "soigneur", "healer"}, {2, "tank", "tank"}, {2, "mage", "mage"},
    {2, "voleur", "rogue"}, {2, "chasseur", "hunter"}, {2, "menteur", "liar"},
    {2, "imbécile", "fool"}, {2, "Horde", "Horde"}, {2, "Alliance", "Alliance"},
    {2, "Skyborne", "Skyborne"}, {2, "groupe", "group"}, {2, "fantôme", "ghost"},
    {3, "trésor", "treasure"}, {3, "coffre", "chest"}, {3, "filon", "ore vein"},
    {3, "herbe", "herb"}, {3, "clé", "key"}, {3, "potion", "potion"},
    {3, "bouclier", "shield"}, {3, "épée", "sword"}, {3, "or", "gold"},
    {3, "butin", "loot"}, {3, "quête", "quest"}, {3, "PNJ", "NPC"},
    {3, "feu de camp", "campfire"}, {3, "maître de vol", "flight master"}, {3, "nourriture", "food"},
    {4, "attaque de dos", "attack from behind"}, {4, "saut", "jumping"}, {4, "course", "running"},
    {4, "furtivité", "stealth"}, {4, "un par un", "one at a time"}, {4, "combat à distance", "ranged combat"},
    {4, "détour", "going around"}, {4, "patience", "patience"}, {4, "persévérance", "perseverance"},
    {4, "prudence", "caution"}, {4, "fuite", "fleeing"}, {4, "nage", "swimming"},
    {4, "regarder en haut", "looking up"}, {4, "regarder en bas", "looking down"}, {4, "repos", "resting"},
    {5, "chute mortelle", "deadly fall"}, {5, "eau profonde", "deep water"}, {5, "piège", "trap"},
    {5, "raccourci", "shortcut"}, {5, "impasse", "dead end"}, {5, "cachette", "hiding place"},
    {5, "vue magnifique", "beautiful view"}, {5, "lieu sûr", "safe spot"}, {5, "chemin", "path"},
    {5, "secret", "secret"}, {5, "illusion", "illusion"}, {5, "réapparition rapide", "fast respawn"},
    {5, "grotte", "cave"}, {5, "sommet", "summit"}, {5, "passage caché", "hidden passage"},
    {6, "espoir", "hope"}, {6, "désespoir", "despair"}, {6, "chance", "luck"},
    {6, "malchance", "bad luck"}, {6, "amitié", "friendship"}, {6, "gloire", "glory"},
    {6, "souffrance", "suffering"}, {6, "mort", "death"}, {6, "vie", "life"},
    {6, "nostalgie", "nostalgia"}, {6, "voyage", "journey"}, {6, "aventure", "adventure"},
    {6, "mystère", "mystery"}, {6, "triomphe", "triumph"}, {6, "le bon vieux temps", "the good old days"},
    {5, "rien à voir", "nothing to see"}, {4, "sieste", "napping"},                      -- 91-92 (v1.3.3)
    {3, "livre", "book"},                                                                -- 93 (v1.4.2)
    {1, "trogg", "trogg"},                                                               -- 94 (v1.6.8)
}

-- Future words do not follow on from 94: each category gets its own block of
-- numbers, so a player on an older version who receives a vestige with a word
-- they do not know yet still reads it, with a stand-in word of the same kind
-- ("enemy" for a new creature) instead of losing the whole message.
-- Add new words to MORE_WORDS with an index inside their category's block,
-- and the same index in every language of Translations.lua. Never reuse one.
ns.WORD_BLOCKS = {          -- [category] = { first, last, stand-in word }
    { 101, 125, 1 },        -- creatures         -> "ennemi" / "enemy"
    { 126, 150, 16 },       -- people            -> "aventurier" / "adventurer"
    { 151, 175, 40 },       -- objects           -> "butin" / "loot"
    { 176, 200, 55 },       -- tactics           -> "prudence" / "caution"
    { 201, 225, 70 },       -- places            -> "secret" / "secret"
    { 226, 250, 88 },       -- feelings, ideas   -> "mystère" / "mystery"
}
ns.WORD_MAX = 250
local MORE_WORDS = {   -- v1.6.9
    [101] = {1, "harpie", "harpy"},
    [102] = {1, "centaure", "centaur"},
    [103] = {1, "huran", "quilboar"},
    [104] = {1, "loup", "wolf"},
    [105] = {1, "ours", "bear"},
    [106] = {1, "mort-vivant", "undead"},
    [107] = {1, "ogre", "ogre"},
    [108] = {1, "troll", "troll"},
    [109] = {1, "naga", "naga"},
    [110] = {1, "dragon", "dragon"},
    [111] = {1, "élémentaire", "elemental"},
    [112] = {1, "démon", "demon"},
    [113] = {1, "gobelin", "goblin"},                   -- v1.8.0
    [114] = {1, "Croisade écarlate", "Scarlet Crusade"},
    [126] = {2, "guerrier", "warrior"},
    [127] = {2, "prêtre", "priest"},
    [128] = {2, "paladin", "paladin"},
    [129] = {2, "druide", "druid"},
    [130] = {2, "chaman", "shaman"},
    [131] = {2, "démoniste", "warlock"},
    [151] = {3, "boîte aux lettres", "mailbox"},
    [152] = {3, "monture", "mount"},
    [153] = {3, "eau", "water"},                        -- v1.8.0
    [201] = {5, "mine", "mine"},
    [202] = {5, "camp", "camp"},
    [203] = {5, "tour", "tower"},
    [204] = {5, "pont", "bridge"},
    [205] = {5, "niveau trop élevé", "high level"},
    [206] = {5, "donjon", "dungeon"},
    [207] = {5, "cimetière", "graveyard"},              -- v1.8.0
    [226] = {6, "danger", "danger"},
    [227] = {6, "aide", "help"},
    [228] = {6, "merci", "thanks"},
}

ns.Words = {}
for i, w in ipairs(RAW_WORDS) do
    ns.Words[i] = { id = i, cat = w[1], text = isFR and w[2] or w[3] }
end
for i, w in pairs(MORE_WORDS) do
    local b = ns.WORD_BLOCKS[w[1]]
    assert(b and i >= b[1] and i <= b[2], "word index outside its category block")
    ns.Words[i] = { id = i, cat = w[1], text = isFR and w[2] or w[3] }
end

-- Known word indices in menu order (1..94, then the category blocks).
ns.WordOrder = {}
for i = 1, ns.WORD_MAX do
    if ns.Words[i] then ns.WordOrder[#ns.WordOrder + 1] = i end
end

-- A known word, or the stand-in for an index in a future block (nil otherwise).
function ns.WordAt(i)
    if type(i) ~= "number" then return nil end
    local w = ns.Words[i]
    if w then return w end
    for _, b in ipairs(ns.WORD_BLOCKS) do
        if i >= b[1] and i <= b[2] then return ns.Words[b[3]] end
    end
    return nil
end

-- First-letter case for every alphabet we ship (Lua's string.upper/lower only
-- know ASCII): Latin accents, Cyrillic, and the Spanish opening marks ¡ ¿,
-- which are skipped so "¡enemigo!" becomes "¡Enemigo!".
local UPPER = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["â"] = "Â", ["á"] = "Á",
    ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["î"] = "Î", ["ô"] = "Ô", ["û"] = "Û", ["ç"] = "Ç",
    ["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü", ["ñ"] = "Ñ", ["ё"] = "Ё" }
local LOWER = {}
for lo, up in pairs(UPPER) do LOWER[up] = lo end
-- Cyrillic а..п (D0 B0-BF) <-> А..П (D0 90-9F), р..я (D1 80-8F) <-> Р..Я (D0 A0-AF)
for i = 0, 15 do
    UPPER[string.char(0xD0, 0xB0 + i)] = string.char(0xD0, 0x90 + i)
    UPPER[string.char(0xD1, 0x80 + i)] = string.char(0xD0, 0xA0 + i)
    LOWER[string.char(0xD0, 0x90 + i)] = string.char(0xD0, 0xB0 + i)
    LOWER[string.char(0xD0, 0xA0 + i)] = string.char(0xD1, 0x80 + i)
end

local function changeFirst(s, map, asciiFn)
    local prefix = ""
    if s:sub(1, 2) == "¡" or s:sub(1, 2) == "¿" then prefix, s = s:sub(1, 2), s:sub(3) end
    local two = s:sub(1, 2)
    if map[two] then return prefix .. map[two] .. s:sub(3) end
    return prefix .. s:sub(1, 1):gsub("%a", asciiFn) .. s:sub(2)
end
function ns.Capitalize(s) return changeFirst(s, UPPER, string.upper) end
function ns.Uncapitalize(s) return changeFirst(s, LOWER, string.lower) end

-- French elision: "Pas de ennemi" -> "Pas d'ennemi" (vowels, accented letters
-- and the silent h of "herbe"; "héros" and "Horde" keep their aspirated h).
local function elide(s)
    if not isFR then return s end
    s = s:gsub(" de ([aeiouyAEIOUY])", " d'%1"):gsub(" de (\195)", " d'%1")
    return (s:gsub(" de herbe", " d'herbe"))
end

-------------------------------------------------------------------------------
-- Rendering. Each language may have grammar (Grammar.lua): a template such as
-- "If only I had {a}..." asks the word for a form ("a key", "food"). A word
-- with no such form in that language uses the plain template instead
-- ("Si seulement j'avais : %s…"), so every index always renders.
-- ns.Grammar = { templates = { [t] = "..." }, form = function(word, slot), post = function(s) }
-------------------------------------------------------------------------------
local function startsWithSlot(tpl)
    return tpl:match("^%%") or tpl:match("^{") or tpl:match("^¡%%") or tpl:match("^¿%%")
        or tpl:match("^¡{") or tpl:match("^¿{")
end

-- One template with one word. inner: the part after a conjunction, whose
-- template's own first letter is lowercased ("mais gare à"), never a word's
-- (templates starting with the word keep "Défias", "Horde"...). Some languages
-- keep it when the template starts with a noun (German "Zeit für").
-- Returns the text and whether a grammar form was used.
function ns.RenderPart(t, w, inner)
    local plain, word = ns.Templates[t], ns.WordAt(w)
    if not plain or not word then return nil end
    local g = ns.Grammar
    local tpl, form = g and g.templates[t], nil
    if tpl then
        local slot = tpl:match("{([%w_]+)}")
        form = slot and g.form(word, slot)
        if not form then tpl = nil end
    end
    tpl = tpl or plain
    if inner and not (ns.keepCapital and ns.keepCapital[t]) and not startsWithSlot(tpl) then
        tpl = ns.Uncapitalize(tpl)
    end
    if form then
        return (tpl:gsub("{[%w_]+}", (form:gsub("%%", "%%%%")))), true
    end
    return tpl:format(word.text), false
end

-- What the composer menu shows for a template: the word as "****".
function ns.TemplateLabel(t)
    local g = ns.Grammar
    local tpl = (g and g.templates[t]) or ns.Templates[t]
    if not tpl then return nil end
    return (tpl:gsub("{[%w_]+}", "****"):gsub("%%s", "****"))
end

-- Renders a phrase from its indices. Returns nil if any index is invalid.
function ns.RenderPhrase(t1, w1, c, t2, w2)
    local s = ns.RenderPart(t1, w1)
    if not s then return nil end
    if c and c > 0 then
        local conj = ns.Conjunctions[c]
        local s2 = conj and ns.RenderPart(t2, w2, true)
        if not s2 then return nil end
        if ns.lang == "zhTW" then
            -- Chinese: no spaces; no comma after a closing ！ ？ or …… ("冒險！但是…")
            local ends = s:sub(-3)
            local sep = (ends == "！" or ends == "？" or ends == "…" or ends == "。") and "" or "，"
            s = s .. sep .. conj .. s2
        else
            s = s .. " " .. conj .. " " .. s2
        end
    end
    if ns.Grammar and ns.Grammar.post then s = ns.Grammar.post(s) end
    return ns.Capitalize(elide(s))
end
