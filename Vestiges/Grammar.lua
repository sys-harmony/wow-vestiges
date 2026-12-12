-- Vestiges - Grammar: each word's little grammar card, per language
-- Only indices travel: grammar is applied when a client shows a phrase, in its
-- own language, so nothing changes on the network and older versions simply
-- keep their plainer wording.
--
-- A template asks for a form with a slot ("If only I had {a}..."); the word's
-- card says how to build it ("a key", "an NPC", "food", "the Horde"). A word
-- with no such form (a set phrase, a verb in a slot that needs a noun) uses
-- the plain template of Locales.lua / Translations.lua instead.
-- Russian (cases) and Chinese (nothing to agree) keep their plain templates.
-- Cards are keyed by word index (append-only, like the words themselves).

local ADDON, ns = ...
local lang = ns.lang
local G = {}

-- First letters that take elision / "an" (ASCII vowels and accented ones).
local ACCENTED = { ["é"] = true, ["è"] = true, ["ê"] = true, ["à"] = true, ["â"] = true, ["î"] = true,
    ["ô"] = true, ["û"] = true, ["É"] = true, ["È"] = true, ["Ê"] = true, ["À"] = true, ["Â"] = true,
    ["Î"] = true, ["Ô"] = true, ["Û"] = true, ["œ"] = true, ["Œ"] = true, ["á"] = true, ["Á"] = true }
local function startsWithVowel(text)
    return text:sub(1, 1):lower():match("[aeiouy]") ~= nil or ACCENTED[text:sub(1, 2)] == true
end
local function has(code, flag) return code:find(flag, 1, true) ~= nil end

-------------------------------------------------------------------------------
-- English: "a"/"an" or nothing, "the" where it reads better.
-- Card: (none) countable · m no article (mass, -ing) · t always "the" ·
-- x set phrase, as is · n "an" despite a consonant letter ("an NPC").
-------------------------------------------------------------------------------
G.en = {
    templates = { [3] = "Be wary of {the}", [4] = "Try {the}", [5] = "Could this be {a}?",
        [6] = "If only I had {a}...", [7] = "Visions of {a}...", [8] = "Time for {the}",
        [11] = "Praise {the}", [12] = "Seek {a}", [15] = "Here lay {a}" },
    cards = {
        [4] = "t", [26] = "t", [27] = "t", [28] = "t", [114] = "t",
        [31] = "m", [34] = "n", [39] = "m", [40] = "m", [42] = "n", [45] = "m",
        [47] = "m", [48] = "m", [49] = "m", [50] = "x", [51] = "m", [52] = "m", [53] = "m", [54] = "m",
        [55] = "m", [56] = "m", [57] = "m", [58] = "m", [59] = "m", [60] = "m", [62] = "m", [72] = "m",
        [76] = "m", [77] = "m", [78] = "m", [79] = "m", [80] = "m", [81] = "m", [82] = "m", [83] = "m",
        [84] = "m", [85] = "m", [87] = "m", [89] = "m", [90] = "x", [91] = "x", [92] = "m",
        [153] = "m", [205] = "x", [226] = "m", [227] = "m", [228] = "x",
    },
    form = function(text, card, slot)
        if has(card, "m") or has(card, "x") then return text end
        if has(card, "t") or slot == "the" then return "the " .. text end
        return ((has(card, "n") or startsWithVowel(text)) and "an " or "a ") .. text
    end,
}

-------------------------------------------------------------------------------
-- French: gender, elision, partitive, à/de + article.
-- Card: m/f gender · p plural · * mass (du, de la) · d abstract, "la mort" rather
-- than "de la mort" · ! always with its article
-- (la Horde) · x set phrase, as is · v infinitive ("regarder en haut").
-- Slots: a (un, une, du, de la), the (le, la, l'), one (un / l'espoir),
-- a0 after "de" (d'un dragon, de gloire), try (le…, or "de" + infinitive),
-- the_v (le…, or the infinitive itself).
-------------------------------------------------------------------------------
local ASPIRATED = { ["Horde"] = true, ["héros"] = true, ["harpie"] = true, ["huran"] = true }
local function frElides(text)
    if text:sub(1, 1):lower() == "h" then return not ASPIRATED[text:match("^%S+")] end
    return startsWithVowel(text)
end
G.fr = {
    templates = { [3] = "Gare à {the}", [4] = "Essayez {try}", [5] = "Peut-être {a} ?",
        [6] = "Si seulement j'avais {a}…", [7] = "Visions de {a0}…", [8] = "L'heure de {the_v}",
        [11] = "Gloire à {the}", [12] = "Cherchez {a}", [13] = "Probablement {a}", [15] = "Ici reposait {one}" },
    cards = {
        [1] = "m", [2] = "m", [3] = "m", [4] = "mp!", [5] = "m", [6] = "m", [7] = "m", [8] = "f", [9] = "m",
        [10] = "m", [11] = "f", [12] = "f", [13] = "m", [14] = "m", [15] = "f", [16] = "m", [17] = "m",
        [18] = "m", [19] = "m", [20] = "m", [21] = "m", [22] = "m", [23] = "m", [24] = "m", [25] = "m",
        [26] = "f!", [27] = "f!", [28] = "x", [29] = "m", [30] = "m", [31] = "m", [32] = "m", [33] = "m",
        [34] = "f", [35] = "f", [36] = "f", [37] = "m", [38] = "f", [39] = "m*", [40] = "m*", [41] = "f",
        [42] = "m", [43] = "m", [44] = "m", [45] = "f*", [46] = "f", [47] = "m", [48] = "f", [49] = "f*",
        [50] = "x", [51] = "m*", [52] = "m", [53] = "f*", [54] = "f*", [55] = "f*", [56] = "f", [57] = "f",
        [58] = "v", [59] = "v", [60] = "m", [61] = "f", [62] = "f*", [63] = "m", [64] = "m", [65] = "f",
        [66] = "f", [67] = "f", [68] = "m", [69] = "m", [70] = "m", [71] = "f", [72] = "f", [73] = "f",
        [74] = "m", [75] = "m", [76] = "m*", [77] = "m*", [78] = "f*", [79] = "f*", [80] = "f*", [81] = "f*",
        [82] = "f*", [83] = "fd", [84] = "fd", [85] = "f*", [86] = "m", [87] = "f*", [88] = "m", [89] = "m",
        [90] = "x", [91] = "x", [92] = "f", [93] = "m", [94] = "m",
        [101] = "f", [102] = "m", [103] = "m", [104] = "m", [105] = "m", [106] = "m", [107] = "m", [108] = "m",
        [109] = "m", [110] = "m", [111] = "m", [112] = "m", [113] = "m", [114] = "f!",
        [126] = "m", [127] = "m", [128] = "m", [129] = "m", [130] = "m", [131] = "m",
        [151] = "f", [152] = "f", [153] = "f*",
        [201] = "f", [202] = "m", [203] = "f", [204] = "m", [205] = "m", [206] = "m", [207] = "m",
        [226] = "m", [227] = "f*", [228] = "x",
    },
    form = function(text, card, slot)
        if has(card, "x") then return text end
        if has(card, "v") then
            if slot == "try" then return "de " .. text end
            if slot == "the_v" then return text end
            return nil
        end
        local fem, el = has(card, "f"), frElides(text)
        if slot == "one" and has(card, "p") then return nil end   -- "Ici reposait" would need "reposaient"
        local def = has(card, "p") and "les " or (el and "l'" or (fem and "la " or "le "))
        if has(card, "!") or has(card, "d") and slot ~= "a0" or slot == "the" or slot == "try" or slot == "the_v" then
            return def .. text
        end
        if has(card, "d") then return text end                 -- a0: "Visions de mort"
        if has(card, "*") then
            if slot == "a" then return (el and "de l'" or (fem and "de la " or "du ")) .. text end
            if slot == "one" then return def .. text end
            return text                                        -- a0: "Visions de gloire"
        end
        if has(card, "p") then return "des " .. text end
        return (fem and "une " or "un ") .. text
    end,
    post = function(s)
        return (s:gsub(" à le ", " au "):gsub(" à les ", " aux "):gsub(" de le ", " du "):gsub(" de les ", " des "))
    end,
}

-------------------------------------------------------------------------------
-- Spanish and Portuguese: gender, articles, a/de + article.
-- Card: m/f · p plural · * mass · ! always with its article · i infinitive
-- (as is) · x set phrase · A feminine with a stressed a ("el agua").
-------------------------------------------------------------------------------
local function romance(art)
    return function(text, card, slot)
        if has(card, "x") or has(card, "i") then return text end
        local fem, pl = has(card, "f"), has(card, "p")
        if slot == "one" and pl then return nil end                -- "yacía"/"jazia" would need a plural
        local def = pl and (fem and art.fp or art.mp) or ((fem and not has(card, "A")) and art.f or art.m)
        if has(card, "!") or slot == "the" then return def .. text end
        if has(card, "*") then
            if slot == "one" then return def .. text end
            return text
        end
        local ind = pl and (fem and art.ufp or art.ump) or ((fem and not has(card, "A")) and art.uf or art.um)
        return ind .. text
    end
end
G.es = {
    templates = { [3] = "Cuidado con {the}", [4] = "Prueba {the}", [5] = "¿Quizás {a}?",
        [6] = "Si tan solo tuviera {a}…", [7] = "Visiones de {a0}…", [8] = "Hora de {the}",
        [11] = "Gloria a {the}", [12] = "Busca {a}", [13] = "Probablemente {a}", [15] = "Aquí yacía {one}" },
    cards = {
        [1] = "m", [2] = "m", [3] = "m", [4] = "mp!", [5] = "m", [6] = "m", [7] = "m", [8] = "f", [9] = "m",
        [10] = "m", [11] = "f", [12] = "f", [13] = "m", [14] = "m", [15] = "f", [16] = "m", [17] = "m",
        [18] = "m", [19] = "m", [20] = "m", [21] = "m", [22] = "m", [23] = "m", [24] = "m", [25] = "m",
        [26] = "f!", [27] = "f!", [28] = "x", [29] = "m", [30] = "m", [31] = "m", [32] = "m", [33] = "m",
        [34] = "f", [35] = "f", [36] = "f", [37] = "m", [38] = "f", [39] = "m*", [40] = "m", [41] = "f",
        [42] = "m", [43] = "f", [44] = "m", [45] = "f*", [46] = "m", [47] = "i", [48] = "i", [49] = "m*",
        [50] = "x", [51] = "m*", [52] = "i", [53] = "f*", [54] = "f*", [55] = "f*", [56] = "i", [57] = "i",
        [58] = "i", [59] = "i", [60] = "i", [61] = "f", [62] = "fp*", [63] = "f", [64] = "m", [65] = "m",
        [66] = "m", [67] = "f", [68] = "m", [69] = "m", [70] = "m", [71] = "f", [72] = "f", [73] = "f",
        [74] = "f", [75] = "m", [76] = "f*", [77] = "f*", [78] = "f*", [79] = "f*", [80] = "f*", [81] = "f*",
        [82] = "m*", [83] = "f*", [84] = "f*", [85] = "f*", [86] = "m", [87] = "f*", [88] = "m", [89] = "m",
        [90] = "x", [91] = "x", [92] = "f", [93] = "m", [94] = "m",
        [101] = "f", [102] = "m", [103] = "m", [104] = "m", [105] = "m", [106] = "m", [107] = "m", [108] = "m",
        [109] = "f", [110] = "m", [111] = "m", [112] = "m", [113] = "m", [114] = "f!",
        [126] = "m", [127] = "m", [128] = "m", [129] = "m", [130] = "m", [131] = "m",
        [151] = "m", [152] = "f", [153] = "fA*",
        [201] = "f", [202] = "m", [203] = "f", [204] = "m", [205] = "m", [206] = "f", [207] = "m",
        [226] = "m", [227] = "f*", [228] = "x",
    },
    form = romance({ m = "el ", f = "la ", mp = "los ", fp = "las ", um = "un ", uf = "una ", ump = "unos ", ufp = "unas " }),
    post = function(s) return (s:gsub(" a el ", " al "):gsub(" de el ", " del ")) end,
}
G.pt = {
    templates = { [3] = "Cuidado com {the}", [4] = "Tente {the}", [5] = "Talvez {a}?",
        [6] = "Se ao menos eu tivesse {a}…", [7] = "Visões de {a0}…", [8] = "Hora de {the}",
        [11] = "Glória a {the}", [12] = "Procure {a}", [13] = "Provavelmente {a}", [15] = "Aqui jazia {one}" },
    cards = {
        [1] = "m", [2] = "m", [3] = "m", [4] = "mp!", [5] = "m", [6] = "m", [7] = "m", [8] = "f", [9] = "m",
        [10] = "m", [11] = "f", [12] = "f", [13] = "m", [14] = "m", [15] = "f", [16] = "m", [17] = "m",
        [18] = "m", [19] = "m", [20] = "m", [21] = "m", [22] = "m", [23] = "m", [24] = "m", [25] = "m",
        [26] = "f!", [27] = "f!", [28] = "x", [29] = "m", [30] = "m", [31] = "m", [32] = "m", [33] = "m",
        [34] = "f", [35] = "f", [36] = "f", [37] = "m", [38] = "f", [39] = "m*", [40] = "m", [41] = "f",
        [42] = "m", [43] = "f", [44] = "m", [45] = "f*", [46] = "m", [47] = "i", [48] = "i", [49] = "f*",
        [50] = "x", [51] = "m*", [52] = "i", [53] = "f*", [54] = "f*", [55] = "f*", [56] = "f", [57] = "i",
        [58] = "i", [59] = "i", [60] = "i", [61] = "f", [62] = "fp*", [63] = "f", [64] = "m", [65] = "m",
        [66] = "m", [67] = "f", [68] = "m", [69] = "m", [70] = "m", [71] = "f", [72] = "m", [73] = "f",
        [74] = "m", [75] = "f", [76] = "f*", [77] = "m*", [78] = "f*", [79] = "m*", [80] = "f*", [81] = "f*",
        [82] = "m*", [83] = "f*", [84] = "f*", [85] = "f*", [86] = "f", [87] = "f*", [88] = "m", [89] = "m",
        [90] = "x", [91] = "x", [92] = "f", [93] = "m", [94] = "m",
        [101] = "f", [102] = "m", [103] = "m", [104] = "m", [105] = "m", [106] = "m", [107] = "m", [108] = "m",
        [109] = "f", [110] = "m", [111] = "m", [112] = "m", [113] = "m", [114] = "f!",
        [126] = "m", [127] = "m", [128] = "m", [129] = "m", [130] = "m", [131] = "m",
        [151] = "f", [152] = "f", [153] = "f*",
        [201] = "f", [202] = "m", [203] = "f", [204] = "f", [205] = "m", [206] = "f", [207] = "m",
        [226] = "m", [227] = "f*", [228] = "x",
    },
    form = romance({ m = "o ", f = "a ", mp = "os ", fp = "as ", um = "um ", uf = "uma ", ump = "uns ", ufp = "umas " }),
    post = function(s)
        return (s:gsub(" de o ", " do "):gsub(" de a ", " da "):gsub(" de os ", " dos "):gsub(" de as ", " das ")
                 :gsub(" a o ", " ao "):gsub(" a a ", " à "):gsub(" a os ", " aos "):gsub(" a as ", " às "))
    end,
}

-------------------------------------------------------------------------------
-- Italian: gender, the articles' many forms (il, lo, l', la, i, gli, le; un,
-- uno, un', una), a/di + article in one word (al, allo, dell'...).
-- Card: m/f · p plural · * mass (dell'oro) · d abstract (no article: "di gloria",
-- but "la speranza" where one is needed) · ! always with its article (l'Orda) ·
-- i infinitive · x set phrase, as is.
-- Slots: a (un, del, or nothing), the (il...), to_the (al...), of_a (di un, di,
-- dell'...), try (il..., or "a" + infinitive), time (del..., or "di" +
-- infinitive), no (nessun, nessuno, nessuna, nessun'), one (un..., or il... for
-- what cannot be counted).
-------------------------------------------------------------------------------
-- "lo", "uno", "gli" go before s + consonant, z, gn, ps, pn, x and y; not before
-- an acronym, read letter by letter ("il PNG").
local function itImpure(text)
    if text:match("^%u%u+$") then return false end
    local a, b = text:sub(1, 1):lower(), text:sub(2, 2):lower()
    return (a == "s" and b:match("^[bcdfghjklmnpqrstvwxz]$") ~= nil) or a == "z" or a == "x" or a == "y"
        or (a == "g" and b == "n") or (a == "p" and (b == "s" or b == "n"))
end
local function itThe(text, fem, pl)
    if pl then
        if fem then return "le " end
        return (startsWithVowel(text) or itImpure(text)) and "gli " or "i "
    end
    if startsWithVowel(text) then return "l'" end
    if fem then return "la " end
    return itImpure(text) and "lo " or "il "
end
local function itOne(text, fem)
    if fem then return startsWithVowel(text) and "un'" or "una " end
    return itImpure(text) and "uno " or "un "
end
local IT_WITH = {
    a  = { ["il "] = "al ",  ["lo "] = "allo ",  ["l'"] = "all'",  ["la "] = "alla ",  ["i "] = "ai ",  ["gli "] = "agli ",  ["le "] = "alle " },
    di = { ["il "] = "del ", ["lo "] = "dello ", ["l'"] = "dell'", ["la "] = "della ", ["i "] = "dei ", ["gli "] = "degli ", ["le "] = "delle " },
}
G.it = {
    templates = { [2] = "{no} in vista", [3] = "Attenzione {to_the}", [4] = "Prova {try}", [5] = "Forse {a}?",
        [6] = "Se solo avessi {a}…", [7] = "Visioni {of_a}…", [8] = "È l'ora {time}",
        [11] = "Gloria {to_the}", [12] = "Cerca {a}", [13] = "Probabilmente {a}", [15] = "Qui giaceva {one}" },
    cards = {
        [1] = "m", [2] = "m", [3] = "m", [4] = "mp!", [5] = "m", [6] = "m", [7] = "m", [8] = "m", [9] = "m",
        [10] = "m", [11] = "f", [12] = "f", [13] = "m", [14] = "m", [15] = "m", [16] = "m", [17] = "m",
        [18] = "m", [19] = "m", [20] = "m", [21] = "m", [22] = "m", [23] = "m", [24] = "m", [25] = "m",
        [26] = "f!", [27] = "f!", [28] = "x", [29] = "m", [30] = "m", [31] = "m", [32] = "m", [33] = "m",
        [34] = "f", [35] = "f", [36] = "f", [37] = "m", [38] = "f", [39] = "m*", [40] = "m", [41] = "f",
        [42] = "m", [43] = "m", [44] = "m", [45] = "m*", [46] = "m", [47] = "i", [48] = "i", [49] = "fd",
        [50] = "x", [51] = "md", [52] = "i", [53] = "fd", [54] = "fd", [55] = "fd", [56] = "i", [57] = "i",
        [58] = "i", [59] = "i", [60] = "i", [61] = "f", [62] = "fp*", [63] = "f", [64] = "f", [65] = "m",
        [66] = "m", [67] = "f", [68] = "m", [69] = "m", [70] = "m", [71] = "f", [72] = "f", [73] = "f",
        [74] = "f", [75] = "m", [76] = "fd", [77] = "fd", [78] = "fd", [79] = "fd", [80] = "fd", [81] = "fd",
        [82] = "fd", [83] = "fd", [84] = "fd", [85] = "fd", [86] = "m", [87] = "f", [88] = "m", [89] = "m",
        [90] = "x", [91] = "x", [92] = "m", [93] = "m", [94] = "m",
        [101] = "f", [102] = "m", [103] = "m", [104] = "m", [105] = "m", [106] = "m", [107] = "m", [108] = "m",
        [109] = "m", [110] = "m", [111] = "m", [112] = "m", [113] = "m", [114] = "f!",
        [126] = "m", [127] = "m", [128] = "m", [129] = "m", [130] = "m", [131] = "m",
        [151] = "f", [152] = "f", [153] = "f*",
        [201] = "f", [202] = "m", [203] = "f", [204] = "m", [205] = "m", [206] = "f", [207] = "m",
        [226] = "m", [227] = "md", [228] = "x",
    },
    form = function(text, card, slot)
        if has(card, "x") then return nil end
        local fem, pl = has(card, "f"), has(card, "p")
        local mass, abstract, always = has(card, "*"), has(card, "d"), has(card, "!")
        local function with(prep) return IT_WITH[prep][itThe(text, fem, pl)] .. text end
        if has(card, "i") then
            if slot == "try" then return (text:sub(1, 1) == "a" and "ad " or "a ") .. text end
            if slot == "time" then return "di " .. text end
            return nil                                            -- "Se solo avessi: saltare…"
        end
        if slot == "the" or slot == "try" then return itThe(text, fem, pl) .. text end
        if slot == "to_the" then return with("a") end
        if slot == "time" then return with("di") end
        if slot == "no" then
            if pl or mass or abstract or always then return nil end  -- "Niente oro in vista"
            if fem then return (startsWithVowel(text) and "nessun'" or "nessuna ") .. text end
            return (itImpure(text) and "nessuno " or "nessun ") .. text
        end
        if slot == "one" then
            if pl then return nil end                             -- "giaceva" would need a plural
            if always or mass or abstract then return itThe(text, fem, pl) .. text end
            return itOne(text, fem) .. text
        end
        if slot == "of_a" then
            if always then return with("di") end
            if mass or abstract or pl then return "di " .. text end
            return "di " .. itOne(text, fem) .. text
        end
        if always then return itThe(text, fem, pl) .. text end    -- slot a
        if abstract or pl then return text end
        if mass then return with("di") end
        return itOne(text, fem) .. text
    end,
}

-------------------------------------------------------------------------------
-- German: gender, case, article, adjective endings, weak nouns.
-- Card: m/f/n gender, p plural · * mass (no article after "ein", "der" kept) ·
-- ~ verbal noun, never an article (Springen) · ! always with its article ·
-- a the first word is an adjective written with its strong ending (seltener
-- Gegner, tiefes Wasser, Untoter) · x set phrase and v verb phrase: plain template.
-- Slots: <case>_<kind>, case nom/acc/dat, kind a (ein), the (der), no (kein), one
-- (ein, or der for a mass noun).
-------------------------------------------------------------------------------
local DE_ART = {
    the = { nom = { m = "der", f = "die", n = "das", p = "die" }, acc = { m = "den", f = "die", n = "das", p = "die" },
            dat = { m = "dem", f = "der", n = "dem", p = "den" } },
    a   = { nom = { m = "ein", f = "eine", n = "ein" }, acc = { m = "einen", f = "eine", n = "ein" },
            dat = { m = "einem", f = "einer", n = "einem" } },
    no  = { nom = { m = "kein", f = "keine", n = "kein", p = "keine" }, acc = { m = "keinen", f = "keine", n = "kein", p = "keine" },
            dat = { m = "keinem", f = "keiner", n = "keinem", p = "keinen" } },
}
local DE_ADJ = {   -- endings after: no article (strong), ein/kein (mixed), der (weak)
    none = { nom = { m = "er", f = "e", n = "es", p = "e" }, acc = { m = "en", f = "e", n = "es", p = "e" },
             dat = { m = "em", f = "er", n = "em", p = "en" } },
    a    = { nom = { m = "er", f = "e", n = "es", p = "en" }, acc = { m = "en", f = "e", n = "es", p = "en" },
             dat = { m = "en", f = "en", n = "en", p = "en" } },
    the  = { nom = { m = "e", f = "e", n = "e", p = "en" }, acc = { m = "en", f = "e", n = "e", p = "en" },
             dat = { m = "en", f = "en", n = "en", p = "en" } },
}
DE_ADJ.no = DE_ADJ.a
local DE_STRONG = { m = "er", f = "e", n = "es", p = "e" }
local DE_WEAK = { [18] = "Helden", [22] = "Schurken", [25] = "Narren", [102] = "Zentauren", [105] = "Bären",
    [110] = "Drachen", [129] = "Druiden", [130] = "Schamanen" }

G.de = {
    templates = { [2] = "{nom_no} voraus", [3] = "Hütet euch vor {dat_the}", [4] = "Versucht es mit {dat_a}",
        [5] = "Vielleicht {nom_a}?", [6] = "Hätte ich nur {acc_a}…", [7] = "Visionen von {dat_a}…",
        [8] = "Zeit für {acc_the}", [11] = "Gepriesen sei {nom_the}", [12] = "Sucht {acc_a}",
        [13] = "Wahrscheinlich {nom_a}", [15] = "Hier ruhte {nom_one}" },
    cards = {
        [1] = "m", [2] = "n", [3] = "m", [4] = "p!", [5] = "m", [6] = "m", [7] = "m", [8] = "f", [9] = "m",
        [10] = "ma", [11] = "f", [12] = "m", [13] = "m", [14] = "m", [15] = "n", [16] = "m", [17] = "m",
        [18] = "m", [19] = "m", [20] = "m", [21] = "m", [22] = "m", [23] = "m", [24] = "m", [25] = "m",
        [26] = "f!", [27] = "f!", [28] = "x", [29] = "f", [30] = "m", [31] = "m", [32] = "f", [33] = "f",
        [34] = "n", [35] = "m", [36] = "m", [37] = "m", [38] = "n", [39] = "n*", [40] = "f*", [41] = "f",
        [42] = "m", [43] = "n", [44] = "m", [45] = "n*", [46] = "m", [47] = "n~", [48] = "n~", [49] = "f*",
        [50] = "x", [51] = "m*", [52] = "m", [53] = "f*", [54] = "f*", [55] = "f*", [56] = "f", [57] = "n~",
        [58] = "v", [59] = "v", [60] = "n~", [61] = "ma", [62] = "na*", [63] = "f", [64] = "f", [65] = "f",
        [66] = "n", [67] = "fa", [68] = "ma", [69] = "m", [70] = "n", [71] = "f", [72] = "ma", [73] = "f",
        [74] = "m", [75] = "ma", [76] = "f*", [77] = "f*", [78] = "n*", [79] = "n*", [80] = "f*", [81] = "m*",
        [82] = "n*", [83] = "m*", [84] = "n*", [85] = "f*", [86] = "f", [87] = "n", [88] = "n", [89] = "m",
        [90] = "x", [91] = "x", [92] = "n", [93] = "n", [94] = "m",
        [101] = "f", [102] = "m", [103] = "m", [104] = "m", [105] = "m", [106] = "ma", [107] = "m", [108] = "m",
        [109] = "f", [110] = "m", [111] = "m", [112] = "m", [113] = "m", [114] = "ma!",
        [126] = "m", [127] = "m", [128] = "m", [129] = "m", [130] = "m", [131] = "m",
        [151] = "m", [152] = "n", [153] = "n*",
        [201] = "f", [202] = "n", [203] = "m", [204] = "f", [205] = "x", [206] = "m", [207] = "m",
        [226] = "f", [227] = "f*", [228] = "x",
    },
    form = function(text, card, slot, id)
        if has(card, "x") or has(card, "v") then return nil end
        local case, kind = slot:match("^(%a+)_(%a+)$")
        local g = (has(card, "p") and "p") or (has(card, "f") and "f") or (has(card, "n") and "n") or "m"
        local mass, verbal = has(card, "*"), has(card, "~")
        if g == "p" and case == "nom" and (kind == "the" or kind == "one") then return nil end   -- "seien", "ruhten"
        if kind == "one" then kind = (mass or verbal) and "the" or "a" end
        local art                                             -- "the", "a", "no" or "none"
        if verbal then art = (kind == "no") and "no" or "none"
        elseif has(card, "!") then art = (kind == "no") and "no" or "the"
        elseif kind == "the" then art = "the"
        elseif kind == "no" then art = "no"
        elseif mass or g == "p" then art = "none"
        else art = "a" end
        local words = text
        if has(card, "a") then                                -- decline the adjective
            local adj, rest = text:match("^(%S+)%s*(.*)$")
            local strong = DE_STRONG[g]
            if adj:sub(-#strong) == strong then
                words = adj:sub(1, -#strong - 1) .. DE_ADJ[art][case][g] .. (rest ~= "" and " " .. rest or "")
            end
        elseif case ~= "nom" and DE_WEAK[id] then
            words = DE_WEAK[id]
        end
        local article = art ~= "none" and DE_ART[art][case][g]
        return article and (article .. " " .. words) or words
    end,
}

-------------------------------------------------------------------------------
-- Korean: the particle follows the word's last syllable (을/를, 이/가).
-- Words not ending in Hangul (NPC, Skyborne) keep the plain template.
-------------------------------------------------------------------------------
local function hangulBatchim(text)
    local b1, b2, b3 = text:byte(-3, -1)
    if not (b1 and b1 >= 0xE0 and b1 < 0xF0 and b2 and b3) then return nil end
    local cp = (b1 - 0xE0) * 4096 + (b2 - 0x80) * 64 + (b3 - 0x80)
    if cp < 0xAC00 or cp > 0xD7A3 then return nil end
    return (cp - 0xAC00) % 28 ~= 0
end
G.ko = {
    templates = { [4] = "{obj} 시도해 보라", [11] = "{obj} 찬양하라", [12] = "{obj} 찾아라", [15] = "여기 {subj} 잠들다" },
    cards = { [50] = "x", [91] = "x", [205] = "x", [228] = "x" },   -- 하나씩, 볼 것 없음, 너무 높은 레벨, 감사
    form = function(text, card, slot)
        if has(card, "x") then return nil end
        local batchim = hangulBatchim(text)
        if batchim == nil then return nil end
        if slot == "obj" then return text .. (batchim and "을" or "를") end
        return text .. (batchim and "이" or "가")
    end,
}

ns.GrammarTables = G   -- for the tests and the phrase lab

local g = G[lang]
if g then
    ns.Grammar = {
        templates = g.templates,
        post = g.post,
        form = function(word, slot)
            return g.form(word.text, g.cards[word.id] or "", slot, word.id)
        end,
    }
end
