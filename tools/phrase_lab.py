"""Phrase lab: renders every template x word in every client language through
the addon's own code, runs automatic checks, rates each part, and writes a
workbook (summary, one sheet per language, Keeper vestiges, checks, method).

    python3 tools/phrase_lab.py [out.xlsx]

How a part is rated
-------------------
Two independent judgments, then the worse wins:
- Grammar, per language and template, from the word's grammatical class
  (countable noun, mass noun, proper name, action, set phrase). It says
  whether the part reads as a correct sentence ("Naturel"), as a telegraphic
  label the genre accepts ("Acceptable"), or as an error ("Bancal").
- Sense, per template and the word's meaning (creature, person, thing...),
  the same in every language: "Try murloc" is odd in any language. A part
  that makes little sense is a player's choice, not something grammar fixes.
The rules below are the founder's tool's judgment, written once and applied
to every part, so the counts can be compared before and after a change.
Russian, Korean and Chinese judgments have lower confidence: a native reader
should confirm them.
"""
import collections, json, pathlib, re, sys
from lupa import lua51

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent / "Vestiges"
STUB = (HERE.parent / "tests" / "wowstub.lua").read_text()

LANGS = [  # (sheet name, client locale, label, confidence)
    ("EN", "enUS", "English", "bonne"),
    ("FR", "frFR", "Français", "bonne"),
    ("DE", "deDE", "Deutsch", "bonne"),
    ("ES", "esES", "Español (AL/EU)", "bonne"),
    ("IT", "itIT", "Italiano", "bonne"),
    ("PT", "ptBR", "Português (BR)", "bonne"),
    ("RU", "ruRU", "Русский", "moyenne"),
    ("KO", "koKR", "한국어", "moyenne"),
    ("ZH", "zhTW", "繁體中文", "moyenne"),
]
N_TEMPLATES, N_CONJ = 15, 10

# ---------------------------------------------------------------------------
# Words: meaning (sem) and grammatical class in English (en) and French (fr).
# sem: creature, person, faction, thing, substance, action, tactic, place, idea, phrase
# en:  c countable, m mass, p proper name, g -ing action, x set phrase
# fr:  n noun, p proper name, v infinitive phrase, x set phrase
# Other languages use the English class: c/m/p -> noun, g -> action, x -> phrase.
# ---------------------------------------------------------------------------
W = {}
def words(ids, sem, en, fr="n"):
    for i in ids: W[i] = (sem, en, fr)
words(list(range(1, 16)) + [94] + list(range(101, 113)), "creature", "c")
words([4], "faction", "p", "p")
words(range(16, 26), "person", "c")
words([29, 30], "person", "c")
words([26, 27, 28], "faction", "p", "p")
words([32, 33, 34, 35, 36, 37, 38, 41, 43, 93, 151, 152], "thing", "c")
words([31], "thing", "m")
words([39, 40, 45], "substance", "m")
words([42, 44], "person", "c")
words([46], "tactic", "c")
words([47, 48, 52, 56, 57, 60, 92], "action", "g")
words([58, 59], "action", "g", "v")
words([49, 51, 53, 54, 55], "tactic", "m")
words([50], "tactic", "x", "x")
words([61, 63, 64, 65, 66, 67, 68, 69, 73, 74, 75, 201, 202, 203, 204, 206], "place", "c")
words([62, 72], "place", "m")
words([70, 71, 86, 88], "idea", "c")
words([76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 87, 89], "idea", "m")
words([90], "idea", "x", "x")
words([91], "phrase", "x", "x")
words([205], "phrase", "x", "n")   # "niveau trop élevé" works as a French noun
# v1.8.0
words([113], "creature", "c")
words([114], "faction", "p", "p")
words(range(126, 132), "person", "c")
words([153], "substance", "m")
words([207], "place", "c")
words([226, 227], "idea", "m")
words([228], "phrase", "x", "x")

# ---------------------------------------------------------------------------
# Sense: template x meaning. "ok" or "odd". Same in every language.
# ---------------------------------------------------------------------------
SEMS = ["creature", "person", "faction", "thing", "substance", "action", "tactic", "place", "idea", "phrase"]
def sense_row(odd):
    return {s: ("odd" if s in odd else "ok") for s in SEMS}
SENSE = {
    1: sense_row({"action", "tactic", "idea", "phrase"}),                       # X ahead
    2: sense_row({"tactic", "phrase"}),                                         # No X ahead
    3: sense_row({"thing", "substance", "tactic", "phrase"}),                   # Be wary of X
    4: sense_row({"creature", "person", "faction", "idea", "phrase"}),          # Try X
    5: sense_row({"action", "tactic"}),                                         # Could this be X?
    6: sense_row({"creature", "faction", "action", "place", "phrase"}),         # If only I had X
    7: sense_row({"tactic", "phrase"}),                                         # Visions of X
    8: sense_row({"creature", "person", "faction", "thing", "place", "phrase"}),# Time for X
    9: sense_row(set()), 10: sense_row(set()),                                  # X! / X?
    11: sense_row({"action", "tactic", "phrase"}),                              # Praise the X
    12: sense_row({"action", "tactic", "phrase"}),                              # Seek X
    13: sense_row({"action", "tactic", "phrase"}),                              # Likely X
    14: sense_row(set()),                                                       # Ahh, X...
    15: sense_row({"substance", "action", "tactic", "place", "phrase"}),        # Here lay X
}
SENSE_OVERRIDE = {  # (template, word) -> ok/odd
    **{(1, i): "ok" for i in (70, 71, 83, 88, 91, 205)},   # secret/illusion/death/mystery/nothing to see/high level ahead
    **{(2, i): "ok" for i in (205,)},
    **{(3, i): "ok" for i in (32, 205)},                  # wary of a chest (mimic), of high level
    **{(4, i): "ok" for i in (50, 78)},                   # try one at a time, try your luck
    **{(5, i): "odd" for i in (91,)},
    **{(6, i): "ok" for i in (64, 66, 68, 69, 152)},      # if only I had a shortcut / hiding place / safe spot / path
    **{(7, i): "ok" for i in (90,)},                      # visions of the good old days
    **{(8, i): "ok" for i in (14, 29, 40, 41, 43, 45, 202, 206)},
    **{(9, i): "ok" for i in (50,)}, **{(13, i): "ok" for i in (91, 205)},
    **{(15, i): "ok" for i in (90,)},
}

# ---------------------------------------------------------------------------
# Grammar, per language. A rule maps a class to (rating, issue).
# ---------------------------------------------------------------------------
N, A, B = "N", "A", "B"
ART = "article manquant"
PROP = "nom propre sans article"
VERB = "forme verbale inadaptée"
FIXED = "tournure figée"
DOUBLE = "article en double"
COLON = "deux-points au lieu d'un accord"
OK = (N, "")

def rule(**by_class):
    return lambda cls: by_class.get(cls, OK)

# Templates without grammar slots ("Enemy ahead", "X!", "Pas de X en vue"):
# judged by the word's class. Templates with slots (Grammar.lua) are judged by
# whether the word had a form: yes = natural, no = the plain template was used.
EN_PLAIN = {
    1: rule(g=(A, VERB), x=(A, FIXED)),
    2: rule(x=(B, FIXED)),
    9: rule(), 10: rule(), 14: rule(),
    13: rule(g=(A, VERB), x=(A, FIXED)),
}
FR_PLAIN = {1: rule(v=(B, VERB), x=(A, FIXED)), 2: rule(v=(B, VERB), x=(B, FIXED))}
FR_OVERRIDE = {(1, 91): (B, FIXED), (1, 205): OK, (2, 205): OK}

def colon_rules(colon, plain):
    """Templates written "Label: %s" read as telegraphic labels (no agreement)."""
    out = {}
    for t in range(1, N_TEMPLATES + 1):
        out[t] = rule(n=(A, COLON), p=(A, COLON), a=(A, COLON), v=(A, COLON), x=(A, COLON)) if t in colon \
            else plain.get(t, rule())
    return out

OTHER_PLAIN = {
    "deDE": {1: rule(a=(A, VERB), x=(A, FIXED))},
    "esES": {1: rule(a=(A, VERB), x=(A, FIXED)), 2: rule(x=(A, FIXED))},
    "itIT": {1: rule(a=(A, VERB), x=(A, FIXED)), 2: rule(x=(A, FIXED))},
    "ptBR": {1: rule(a=(A, VERB), x=(A, FIXED)), 2: rule(x=(A, FIXED))},
    "koKR": {t: rule(x=(A, FIXED)) for t in (1, 2, 3, 5, 6, 7, 8, 13)},
    "ruRU": colon_rules({2, 3, 4, 5, 6, 7, 8, 11, 12, 13, 15}, {1: rule(a=(A, VERB), x=(A, FIXED))}),
    "zhTW": {t: rule(x=(A, FIXED)) for t in (1, 2, 6, 7, 8, 11, 12, 15)},
}
PLAIN_FALLBACK = "formule simple (pas de forme pour ce mot)"
FIXABLE = {ART, PROP, VERB, COLON, DOUBLE, "pluriel ou article attendu", "article « the » de trop", "ordre des mots télégraphique"}

def grammar(loc, t, wid, slotted, used):
    """slotted: the template has a grammar slot in this language; used: the word had a form."""
    sem, en, fr = W[wid]
    if slotted:
        return OK if used else (A, PLAIN_FALLBACK)
    if loc == "enUS":
        return EN_PLAIN.get(t, rule())(en)
    if loc == "frFR":
        return FR_OVERRIDE.get((t, wid)) or FR_PLAIN.get(t, rule())(fr)
    cls = {"c": "n", "m": "n", "p": "p", "g": "a", "x": "x"}[en]
    if wid == 205: cls = "x"
    return OTHER_PLAIN[loc].get(t, rule())(cls)

def sense(t, wid):
    return SENSE_OVERRIDE.get((t, wid)) or SENSE[t][W[wid][0]]


# ---------------------------------------------------------------------------
# Words worth adding (founder's review, December 2026). A line disappears from
# the workbook once its English word exists in the addon.
# (priority, category, English, French, why, example)
# ---------------------------------------------------------------------------
SUGGESTIONS = [
    ("1 Haute", "Gens", "warrior", "guerrier", "Seules trois classes existent (mage, voleur, chasseur) : impossible de dire « il manque un guerrier ».", "If only I had warrior..."),
    ("1 Haute", "Gens", "priest", "prêtre", "Classe manquante ; le soigneur le plus courant.", "Praise the priest"),
    ("1 Haute", "Gens", "paladin", "paladin", "Classe manquante.", "Could this be paladin?"),
    ("1 Haute", "Gens", "druid", "druide", "Classe manquante.", "Druid ahead"),
    ("1 Haute", "Gens", "shaman", "chaman", "Classe manquante.", "If only I had shaman..."),
    ("1 Haute", "Gens", "warlock", "démoniste", "Classe manquante.", "Be wary of warlock"),
    ("1 Haute", "Idées", "danger", "danger", "L'avertissement le plus simple n'existe pas : on doit passer par « gare à » + un nom précis.", "Danger ahead"),
    ("1 Haute", "Idées", "help", "aide", "L'appel à l'aide est au cœur de ce genre de messages.", "If only I had help..."),
    ("1 Haute", "Idées", "thanks", "merci", "Le remerciement manque ; « %s! » donne « Thanks! », le message social le plus fréquent dans les jeux à messages.", "Thanks!"),
    ("1 Haute", "Lieux et situations", "graveyard", "cimetière", "Vestiges suit les morts ; le cimetière et la course au corps reviennent sans cesse.", "Graveyard ahead"),
    ("1 Haute", "Objets", "water", "eau", "La boisson pour le mana ; « eau profonde » n'existe que comme danger.", "If only I had water..."),
    ("1 Haute", "Créatures", "goblin", "gobelin", "La KapitalRisk est partout (Tarides, Serres-Rocheuses, Strangleronce) et aucun mot ne la désigne.", "Goblin ahead"),
    ("1 Haute", "Créatures", "Scarlet Crusade", "Croisade écarlate", "Faction ennemie majeure de Tirisfal et des Maleterres, au même titre que les Défias.", "Be wary of Scarlet Crusade"),
    ("2 Moyenne", "Créatures", "Scourge", "Fléau", "Les Maleterres : « mort-vivant » décrit la créature, pas l'armée.", "Visions of Scourge..."),
    ("2 Moyenne", "Créatures", "satyr", "satyre", "Orneval, Gangrebois, Désolace.", "Satyr ahead"),
    ("2 Moyenne", "Créatures", "furbolg", "furbolg", "Orneval, Gangrebois, Sombrivage.", "Furbolg ahead"),
    ("2 Moyenne", "Créatures", "worgen", "worgen", "Forêt des Pins-Argentés, Bois de la Pénombre.", "Be wary of worgen"),
    ("2 Moyenne", "Créatures", "boar", "sanglier", "Une des premières bêtes rencontrées partout.", "Boar ahead"),
    ("2 Moyenne", "Créatures", "crocolisk", "crocilisque", "Les Paluns, les marais : souvent ce qui tue près de l'eau.", "Be wary of crocolisk"),
    ("2 Moyenne", "Créatures", "scorpid", "scorpide", "Durotar, Tanaris, Terres ingrates.", "Scorpid ahead"),
    ("2 Moyenne", "Gens", "player", "joueur", "Utile sur les serveurs JcJ et pour parler des autres joueurs.", "Be wary of player"),
    ("2 Moyenne", "Gens", "guild", "guilde", "Recrutement, rendez-vous, souvenirs de guilde.", "Praise the guild"),
    ("2 Moyenne", "Gens", "merchant", "marchand", "Où vendre, où réparer.", "If only I had merchant..."),
    ("2 Moyenne", "Objets", "mana", "mana", "« Si seulement j'avais du mana » est un classique.", "If only I had mana..."),
    ("2 Moyenne", "Objets", "bandage", "bandage", "Soin hors combat de toutes les classes.", "Try bandage"),
    ("2 Moyenne", "Objets", "armor", "armure", "Récompenses, équipement, réparation.", "Seek armor"),
    ("2 Moyenne", "Lieux et situations", "inn", "auberge", "Repos, pierre de foyer, point de rendez-vous.", "Inn ahead"),
    ("2 Moyenne", "Lieux et situations", "road", "route", "Le vestige « danger » de Strangleronce dirait mieux « restez sur la route ».", "Seek road"),
    ("2 Moyenne", "Lieux et situations", "elevator", "ascenseur", "Mille Pointes, Fossoyeuse : une cause de chute mortelle célèbre.", "Be wary of elevator"),
    ("2 Moyenne", "Lieux et situations", "boat", "bateau", "Ménethil, Theramore, Auberdine, Baie-du-Butin.", "Boat ahead"),
    ("2 Moyenne", "Lieux et situations", "zeppelin", "zeppelin", "Le transport de la Horde.", "Zeppelin ahead"),
    ("2 Moyenne", "Tactiques", "climbing", "escalade", "Les raccourcis par les parois sont un sujet de vestige typique.", "Try climbing"),
    ("2 Moyenne", "Idées", "fear", "peur", "Contrepoint de « espoir » et « courage ».", "Visions of fear..."),
    ("2 Moyenne", "Idées", "courage", "courage", "Encouragement avant un passage difficile.", "If only I had courage..."),
    ("3 Basse", "Objets", "bag", "sac", "Récompenses de quête recherchées.", "Seek bag"),
    ("3 Basse", "Objets", "map", "carte", "Indices et énigmes.", "Seek map"),
    ("3 Basse", "Objets", "fish", "poisson", "Pêche, nourriture.", "Fish ahead"),
    ("3 Basse", "Lieux et situations", "ruins", "ruines", "Repère très fréquent dans les zones.", "Ruins ahead"),
    ("3 Basse", "Lieux et situations", "waterfall", "cascade", "Repère, saut, énigmes (comme l'indice des Hinterlands).", "Try jumping but be wary of waterfall"),
    ("3 Basse", "Tactiques", "waiting", "attente", "« Patience » existe, mais pas l'action d'attendre une réapparition.", "Time for waiting"),
    ("3 Basse", "Idées", "honor", "honneur", "Ton JcJ et chevaleresque.", "Praise the honor"),
    ("3 Basse", "Idées", "revenge", "vengeance", "Après une mort, le message qui vient naturellement.", "Time for revenge"),
]

# ---------------------------------------------------------------------------
# Rendering through the addon
# ---------------------------------------------------------------------------
def runtime(loc):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(STUB); L.execute(f'SIM.locale = "{loc}"'); L.execute("NS = {}")
    for f in ["Locales.lua", "Translations.lua", "Grammar.lua", "Seeds.lua"]:
        L.globals().SRC = (ROOT / f).read_text(encoding="utf-8")
        L.execute(f'local fn = assert(loadstring(SRC, "@{f}")); fn("Vestiges", NS)')
    return L

# ---------------------------------------------------------------------------
# Automatic checks
# ---------------------------------------------------------------------------
LATIN = re.compile(r"[A-Za-z]")
def auto_checks(loc, s):
    issues = []
    if s is None: return ["rendu impossible"]
    if "  " in s: issues.append("double espace")
    if "%" in s: issues.append("marqueur %s resté")
    if s != s.strip(): issues.append("espace en bord")
    if loc == "frFR":
        if re.search(r"\S[!?]", s.replace("…", "")): issues.append("espace manquante avant ! ou ?")
        if re.search(r"\S:", s): issues.append("espace manquante avant :")
        if re.search(r" de [aeiouyéèêàâîôûAEIOUYÉ]", s): issues.append("élision manquante")
    elif loc in ("enUS", "deDE", "esES", "itIT", "ptBR", "ruRU"):
        if re.search(r" [!?:]", s): issues.append("espace avant ponctuation")
    if loc == "enUS":
        if re.search(r"\ba [aeiouAEIOU]", s): issues.append("« a » devant une voyelle")
        if re.search(r"\ban (?!NPC|herb)[b-df-hj-np-tv-zB-DF-HJ-NP-TV-Z]", s): issues.append("« an » devant une consonne")
        if re.search(r"\bthe the\b|\ba the\b", s): issues.append("article en double")
    if loc == "frFR" and re.search(r" (à|de) les? ", s): issues.append("contraction manquante (au, aux, du, des)")
    if loc == "esES" and re.search(r" (a|de) el ", s): issues.append("contraction manquante (al, del)")
    if loc == "itIT" and re.search(r" (a|di) (il|lo|la|i|gli|le) | (a|di) l'", s): issues.append("contraction manquante (al, del, dell'…)")
    if loc == "ptBR" and re.search(r" (a|de) (o|a|os|as) ", s): issues.append("contraction manquante (ao, à, do, da)")
    if loc == "deDE" and re.search(r"\b(der|die|das|dem|den|ein|eine|einen|einem|einer|kein|keine) (der|die|das|dem|den|ein|eine)\b", s):
        issues.append("article en double")
    if loc == "esES":
        if "?" in s and "¿" not in s: issues.append("¿ manquant")
        if "!" in s and "¡" not in s: issues.append("¡ manquant")
    if loc == "zhTW" and re.search(r"[?!,]", s): issues.append("ponctuation demi-chasse")
    if loc in ("ruRU", "koKR", "zhTW"):
        latin = [m for m in re.findall(r"[A-Za-z]+", s) if m not in ("Skyborne", "NPC")]
        if latin: issues.append("lettres latines : " + " ".join(latin))
    if loc not in ("koKR", "zhTW") and s[:1].isalpha() and not s[:1].isupper(): issues.append("pas de majuscule")
    return issues

# ---------------------------------------------------------------------------
def main(out_path):
    book, parts, checks, keeper = {}, [], [], []
    for sheet, loc, label, conf in LANGS:
        L = runtime(loc)
        g = L.eval
        tpls = [g(f"NS.Templates[{t}]") for t in range(1, N_TEMPLATES + 1)]
        conj = [g(f"NS.Conjunctions[{c}]") for c in range(1, N_CONJ + 1)]
        cats = [g(f"NS.Categories[{c}]") for c in range(1, 7)]
        order = list(g("NS.WordOrder").values())
        wtext = {i: g(f"NS.Words[{i}].text") for i in order}
        wcat = {i: g(f"NS.Words[{i}].cat") for i in order}
        book[loc] = dict(tpls=tpls, conj=conj, cats=cats, order=order, wtext=wtext, wcat=wcat)
        slotted = set(g("NS.Grammar and NS.Grammar.templates or {}").keys()) if g("NS.Grammar ~= nil") else set()
        if slotted: tpls = [g(f"NS.TemplateLabel({t})").replace("****", "%s") for t in range(1, N_TEMPLATES + 1)]
        missing = [i for i in order if i not in W]
        if missing: sys.exit(f"phrase_lab: words without a class: {missing} (add them to W)")
        # words: duplicates in one language are ambiguous
        seen = collections.defaultdict(list)
        for i in order: seen[wtext[i].lower()].append(i)
        for text, ids in seen.items():
            if len(ids) > 1: checks.append((sheet, "mot en double", f"« {text} » = mots {ids}", ""))
        for i in order:
            for t in range(1, N_TEMPLATES + 1):
                s = g(f"NS.RenderPhrase({t}, {i}, 0, 0, 0)")
                used = bool(L.execute(f"return select(2, NS.RenderPart({t}, {i}))"))
                gr, gi = grammar(loc, t, i, t in slotted, used)
                se = sense(t, i)
                auto = auto_checks(loc, s)
                if se == "odd": note = "Bancal (sens)"
                elif gr == B or auto: note = "Bancal (grammaire)"
                elif gr == A: note = "Acceptable"
                else: note = "Naturel"
                issues = [x for x in [gi] + auto if x]
                if se == "odd": issues.append("sens douteux")
                fixable = "oui" if (gi in FIXABLE and se == "ok") else ("non (choix du joueur)" if se == "odd" else "")
                parts.append(dict(sheet=sheet, loc=loc, t=t, tpl=tpls[t - 1], w=i, word=wtext[i],
                                  cat=cats[wcat[i] - 1], render=s, gram=gr, sense=se, note=note,
                                  issues=", ".join(issues), fixable=fixable, conf=conf))
                for a in auto: checks.append((sheet, a, s or "", f"formule {t}, mot {i}"))
        # joins: every template pair with every conjunction, one representative word
        rep = 1
        for t1 in range(1, N_TEMPLATES + 1):
            for c in range(1, N_CONJ + 1):
                for t2 in range(1, N_TEMPLATES + 1):
                    s = g(f"NS.RenderPhrase({t1}, {rep}, {c}, {t2}, {rep})")
                    auto = [a for a in auto_checks(loc, s)]
                    if loc == "zhTW" and re.search(r"[！？…]，", s or ""): auto.append("virgule après ！/？")
                    if loc not in ("koKR", "zhTW") and s:
                        second = s.split(" " + conj[c - 1] + " ", 1)
                        if len(second) == 2 and second[1][:1].isupper() and not tpls[t2 - 1].startswith(("%", "¿%", "¡%")) \
                                and loc != "deDE":
                            auto.append("majuscule après la conjonction")
                    for a in auto: checks.append((sheet, "liaison : " + a, s or "", f"formules {t1}+{t2}, conj. {c}"))
        # Keeper vestiges as each client shows them
        for s_ in g("NS.SEEDS").values():
            keeper.append((s_.id, sheet, g(f"NS.RenderPhrase({s_.t1}, {s_.w1}, {s_.c or 0}, {s_.t2 or 0}, {s_.w2 or 0})")))
    write_book(out_path, book, parts, checks, keeper)
    return parts, checks

# ---------------------------------------------------------------------------
# Workbook
# ---------------------------------------------------------------------------
def write_book(out_path, book, parts, checks, keeper):
    from openpyxl import Workbook
    from openpyxl.styles import Font, PatternFill, Alignment
    wb = Workbook()
    bold = Font(bold=True)
    head_fill = PatternFill("solid", fgColor="2B2B2B"); head_font = Font(bold=True, color="FFFFFF")
    note_fill = {"Naturel": "D9EAD3", "Acceptable": "FFF2CC", "Bancal (grammaire)": "F4CCCC", "Bancal (sens)": "E6E6E6"}

    def header(ws, row, cols):
        for j, c in enumerate(cols, 1):
            cell = ws.cell(row=row, column=j, value=c); cell.font = head_font; cell.fill = head_fill

    # ---- Summary
    ws = wb.active; ws.title = "Résumé"
    ws["A1"] = "Laboratoire des phrases de Vestiges"; ws["A1"].font = Font(bold=True, size=14)
    total_per = len(next(iter(book.values()))["order"]) * N_TEMPLATES
    ws["A2"] = (f"{N_TEMPLATES} formules × {len(next(iter(book.values()))['order'])} mots = {total_per} morceaux de phrase "
                f"par langue, {total_per * len(LANGS)} en tout. Rendus par le code de l'addon.")
    ws["A4"] = "Langue"; r = 4
    cols = ["Langue", "Naturel", "Acceptable", "Bancal (grammaire)", "Bancal (sens)",
            "Naturel parmi les morceaux sensés", "Naturel possible avec des fiches de grammaire",
            "Corrigeables par une fiche de grammaire", "Confiance"]
    header(ws, r, cols)
    by_lang = collections.defaultdict(list)
    for p in parts: by_lang[p["sheet"]].append(p)
    for sheet, loc, label, conf in LANGS:
        ps = by_lang[sheet]; cnt = collections.Counter(p["note"] for p in ps)
        sensible = [p for p in ps if p["sense"] == "ok"]
        nat = sum(1 for p in sensible if p["note"] == "Naturel")
        fix = sum(1 for p in ps if p["fixable"] == "oui")
        r += 1
        ws.append([label, cnt["Naturel"], cnt["Acceptable"], cnt["Bancal (grammaire)"], cnt["Bancal (sens)"],
                   nat / len(sensible), (nat + fix) / len(sensible), fix, conf])
        ws.cell(row=r, column=6).number_format = "0%"; ws.cell(row=r, column=7).number_format = "0%"
    base_file = HERE / "phrase_lab_baseline.json"
    if base_file.exists():
        base = json.loads(base_file.read_text(encoding="utf-8"))
        r += 2
        ws.cell(row=r, column=1, value=f"Naturel parmi les morceaux sensés : version {base['version']} → aujourd'hui").font = bold
        r += 1
        header(ws, r, ["Langue", f"Version {base['version']}", "Aujourd'hui", "Écart"])
        for sheet, loc, label, conf in LANGS:
            ps = [p for p in by_lang[sheet] if p["sense"] == "ok"]
            now = sum(1 for p in ps if p["note"] == "Naturel") / len(ps)
            before = base["naturel_parmi_sensés"].get(label)
            ws.append([label, before, now, (now - before) if before is not None else None]); r += 1
            for j in (2, 3, 4): ws.cell(row=r, column=j).number_format = "0%"
            ws.cell(row=r, column=4).number_format = "+0%;-0%;0%"
    r += 2
    ws.cell(row=r, column=1, value="Naturel parmi les morceaux sensés, par formule").font = bold
    r += 1
    header(ws, r, ["Formule (anglais)"] + [s for s, _, _, _ in LANGS])
    for t in range(1, N_TEMPLATES + 1):
        row = [book["enUS"]["tpls"][t - 1]]
        for sheet, loc, _, _ in LANGS:
            ps = [p for p in by_lang[sheet] if p["t"] == t and p["sense"] == "ok"]
            row.append(sum(1 for p in ps if p["note"] == "Naturel") / len(ps) if ps else None)
        ws.append(row); r += 1
        for j in range(2, 2 + len(LANGS)): ws.cell(row=r, column=j).number_format = "0%"
    r += 2
    ws.cell(row=r, column=1, value="Problèmes les plus fréquents (morceaux sensés)").font = bold
    r += 1
    header(ws, r, ["Langue", "Problème", "Morceaux", "Corrigeable par une fiche de grammaire"])
    for sheet, loc, label, conf in LANGS:
        cnt = collections.Counter()
        for p in by_lang[sheet]:
            if p["sense"] != "ok": continue
            for issue in p["issues"].split(", "):
                if issue: cnt[issue] += 1
        for issue, n in cnt.most_common(4):
            ws.append([label, issue, n, "oui" if issue in FIXABLE else "non"]); r += 1
    r += 2
    auto_cnt = collections.Counter(c[0] for c in checks)
    ws.cell(row=r, column=1, value="Contrôles automatiques (détail dans l'onglet Contrôles)").font = bold
    r += 1
    header(ws, r, ["Langue", "Signalements"])
    for sheet, loc, label, conf in LANGS:
        ws.append([label, auto_cnt.get(sheet, 0)]); r += 1
    ws.column_dimensions["A"].width = 30
    for col in "BCDEFGHI": ws.column_dimensions[col].width = 15
    ws.freeze_panes = "A5"

    # ---- One sheet per language
    for sheet, loc, label, conf in LANGS:
        ws = wb.create_sheet(sheet)
        cols = ["Note", "Rendu", "Problème", "Corrigeable", "Formule", "Mot", "Catégorie", "Formule n°", "Mot n°"]
        header(ws, 1, cols)
        for p in by_lang[sheet]:
            ws.append([p["note"], p["render"], p["issues"], p["fixable"], p["tpl"], p["word"], p["cat"], p["t"], p["w"]])
            ws.cell(row=ws.max_row, column=1).fill = PatternFill("solid", fgColor=note_fill[p["note"]])
        ws.freeze_panes = "A2"; ws.auto_filter.ref = ws.dimensions
        for col, wdt in zip("ABCDEFGHI", (18, 42, 32, 20, 26, 20, 16, 11, 9)): ws.column_dimensions[col].width = wdt

    # ---- Keeper vestiges in every language
    ws = wb.create_sheet("Gardien")
    header(ws, 1, ["ID"] + [label for _, _, label, _ in LANGS])
    rows = collections.OrderedDict()
    for sid, sheet, text in keeper: rows.setdefault(sid, {})[sheet] = text
    for sid in sorted(rows):
        ws.append([sid] + [rows[sid].get(s) for s, _, _, _ in LANGS])
    ws.freeze_panes = "B2"; ws.auto_filter.ref = ws.dimensions
    ws.column_dimensions["A"].width = 9
    for j in range(2, 2 + len(LANGS)): ws.column_dimensions[ws.cell(row=1, column=j).column_letter].width = 40

    # ---- Automatic checks
    ws = wb.create_sheet("Contrôles")
    header(ws, 1, ["Langue", "Contrôle", "Rendu", "Où"])
    for c in checks: ws.append(list(c))
    if not checks: ws.append(["Toutes", "aucun signalement", "", "13 680 morceaux et 18 000 liaisons contrôlés"])
    ws.freeze_panes = "A2"; ws.auto_filter.ref = ws.dimensions
    for col, wdt in zip("ABCD", (8, 34, 60, 26)): ws.column_dimensions[col].width = wdt

    # ---- Missing words
    ws = wb.create_sheet("Mots manquants")
    header(ws, 1, ["Priorité", "Catégorie", "Mot (anglais)", "Mot (français)", "Pourquoi", "Exemple (anglais)"])
    known = {t.lower() for t in book["enUS"]["wtext"].values()}
    for row in SUGGESTIONS:
        if row[2].lower() not in known: ws.append(list(row))
    ws.freeze_panes = "A2"; ws.auto_filter.ref = ws.dimensions
    for col, wdt in zip("ABCDEF", (11, 18, 16, 18, 70, 34)): ws.column_dimensions[col].width = wdt

    # ---- Method
    ws = wb.create_sheet("Méthode")
    for line in [
        "Comment ce laboratoire est construit",
        "",
        "Chaque morceau de phrase (une formule + un mot) est rendu par le code de l'addon, dans chaque langue du client.",
        "Deux jugements indépendants, le pire des deux donne la note :",
        "• Grammaire. Formule avec emplacement de grammaire (Grammar.lua) : Naturel si le mot a sa forme (« a key », « au troll »), Acceptable s'il garde la formule simple.",
        "   Formule simple (« Enemy ahead », « X ! ») : selon la classe du mot (nom dénombrable, nom de masse, nom propre, action, tournure figée).",
        "   Naturel : se lit comme une phrase correcte. Acceptable : étiquette télégraphique que le genre accepte (« Gare à : troll »). Bancal : faute.",
        "• Sens, par formule et selon ce que désigne le mot, identique dans toutes les langues (« Try murloc » est étrange partout).",
        "   Un morceau peu sensé est un choix du joueur : aucune fiche de grammaire ne le corrige.",
        "Les règles sont écrites une fois dans tools/phrase_lab.py et appliquées à tous les morceaux : on peut comparer les chiffres avant et après chaque changement.",
        "Le russe, le coréen et le chinois sont jugés avec une confiance moyenne : un lecteur natif doit confirmer.",
        "",
        "Contrôles automatiques : rendu impossible, double espace, marqueur resté, ponctuation de chaque langue (espaces françaises, ¿ ¡ espagnols,",
        "« a »/« an » anglais, contractions françaises, espagnoles et portugaises (au, al, ao, à…), articles allemands en double,",
        "pleine chasse chinoise), majuscule initiale, élision française, lettres latines en russe/coréen/chinois, mots en double dans une langue,",
        "et toutes les liaisons : chaque paire de formules avec chaque conjonction (2 250 phrases par langue).",
        "",
        "Corrigeable = « oui » quand une fiche de grammaire par mot (article, genre, cas, forme verbale) rendrait le morceau naturel.",
        "Relancer : python3 tools/phrase_lab.py (écrit tools/phrase_lab.xlsx).",
    ]:
        ws.append([line])
    ws["A1"].font = Font(bold=True, size=13)
    ws.column_dimensions["A"].width = 140

    wb.save(out_path)

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else str(HERE / "phrase_lab.xlsx")
    parts, checks = main(out)
    c = collections.Counter((p["sheet"], p["note"]) for p in parts)
    for sheet, *_ in LANGS:
        print(sheet, {k: c[(sheet, k)] for k in ("Naturel", "Acceptable", "Bancal (grammaire)", "Bancal (sens)")})
    print("checks:", collections.Counter(x[0] + " " + x[1].split(" :")[0] for x in checks).most_common(20))
    print("written", out)
