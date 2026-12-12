"""Each word's grammar card, in every language."""
from harness import Client, check

print("30. Grammar: each word's card, in every language")
GR = {loc: Client("G" + loc, locale=loc, seed=260) for loc in ("enUS", "frFR", "deDE", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhTW")}
def r(loc, *idx): return GR[loc].eval("NS.RenderPhrase(%s)" % ", ".join(map(str, idx + (0,) * (5 - len(idx)))))
expect = [
    ("enUS", (6, 35), "If only I had a key..."), ("enUS", (6, 45), "If only I had food..."),
    ("enUS", (5, 42), "Could this be an NPC?"), ("enUS", (11, 26), "Praise the Horde"),
    ("enUS", (11, 81), "Praise glory"), ("enUS", (11, 90), "Praise the good old days"),
    ("enUS", (12, 227), "Seek help"), ("enUS", (1, 1), "Enemy ahead"), ("enUS", (13, 10), "Likely rare enemy"),
    ("frFR", (3, 108), "Gare au troll"), ("frFR", (3, 4), "Gare aux Défias"), ("frFR", (3, 12), "Gare à l'embuscade"),
    ("frFR", (6, 78), "Si seulement j'avais de la chance…"), ("frFR", (6, 153), "Si seulement j'avais de l'eau…"),
    ("frFR", (7, 110), "Visions d'un dragon…"), ("frFR", (7, 81), "Visions de gloire…"), ("frFR", (7, 90), "Visions du bon vieux temps…"),
    ("frFR", (8, 92), "L'heure de la sieste"), ("frFR", (8, 58), "L'heure de regarder en haut"),
    ("frFR", (4, 58), "Essayez de regarder en haut"), ("frFR", (12, 75), "Cherchez un passage caché"),
    ("frFR", (15, 76), "Ici reposait l'espoir"), ("frFR", (5, 83), "Peut-être la mort ?"),
    ("frFR", (3, 103), "Gare au huran"), ("frFR", (3, 34), "Gare à l'herbe"),
    ("deDE", (6, 18), "Hätte ich nur einen Helden…"), ("deDE", (6, 10), "Hätte ich nur einen seltenen Gegner…"),
    ("deDE", (3, 62), "Hütet euch vor dem tiefen Wasser"), ("deDE", (7, 62), "Visionen von tiefem Wasser…"),
    ("deDE", (2, 63), "Keine Falle voraus"), ("deDE", (11, 106), "Gepriesen sei der Untote"),
    ("deDE", (12, 114), "Sucht den Scharlachroten Kreuzzug"), ("deDE", (4, 47), "Versucht es mit Springen"),
    ("esES", (11, 14), "Gloria al jefe"), ("esES", (8, 14), "Hora del jefe"), ("esES", (3, 153), "Cuidado con el agua"),
    ("esES", (5, 39), "¿Quizás oro?"), ("esES", (3, 62), "Cuidado con las aguas profundas"),
    ("itIT", (3, 1), "Attenzione al nemico"), ("itIT", (3, 6), "Attenzione allo gnoll"), ("itIT", (3, 12), "Attenzione all'imboscata"),
    ("itIT", (3, 42), "Attenzione al PNG"), ("itIT", (2, 37), "Nessuno scudo in vista"), ("itIT", (2, 34), "Nessun'erba in vista"),
    ("itIT", (6, 39), "Se solo avessi dell'oro…"), ("itIT", (7, 4), "Visioni dei Defias…"), ("itIT", (7, 81), "Visioni di gloria…"),
    ("itIT", (8, 92), "È l'ora del pisolino"), ("itIT", (8, 57), "È l'ora di nuotare"), ("itIT", (4, 52), "Prova ad aggirare"),
    ("itIT", (11, 26), "Gloria all'Orda"), ("itIT", (12, 130), "Cerca uno sciamano"), ("itIT", (15, 76), "Qui giaceva la speranza"),
    ("ptBR", (11, 26), "Glória à Horda"), ("ptBR", (8, 14), "Hora do chefe"), ("ptBR", (11, 14), "Glória ao chefe"),
    ("koKR", (12, 1), "적을 찾아라"), ("koKR", (12, 14), "우두머리를 찾아라"), ("koKR", (15, 18), "여기 영웅이 잠들다"),
    ("koKR", (15, 14), "여기 우두머리가 잠들다"), ("koKR", (3, 63), "함정 주의"),
    ("ruRU", (3, 63), "Осторожно: ловушка"), ("zhTW", (6, 35), "要是有鑰匙就好了……"),
]
bad = [(loc, i, r(loc, *i), want) for loc, i, want in expect if r(loc, *i) != want]
check(not bad, f"grammar forms in every language: articles, gender, contractions, cases, particles {bad[:3] or ''}")
fallback = [("frFR", (3, 58), "Gare à : regarder en haut"), ("frFR", (15, 4), "Ici reposait : Défias"),
            ("deDE", (11, 4), "Gepriesen sei: Defias"), ("deDE", (2, 91), "Voraus keine Spur von: nichts zu sehen"),
            ("esES", (15, 62), "Aquí yacía: aguas profundas"), ("itIT", (6, 47), "Se solo avessi: saltare…"),
            ("itIT", (2, 39), "Niente oro in vista"), ("koKR", (12, 42), "찾아라: NPC")]
bad = [(loc, i, r(loc, *i)) for loc, i, want in fallback if r(loc, *i) != want]
check(not bad, f"a word with no fitting form keeps the plain template (verbs, set phrases, plural subjects, NPC) {bad or ''}")
check(r("frFR", 1, 1, 2, 3, 108) == "Ennemi en vue mais gare au troll" and r("deDE", 1, 1, 2, 2, 1) == "Feind voraus aber kein Feind voraus"
      and r("esES", 1, 1, 2, 5, 14) == "Enemigo más adelante pero ¿quizás un jefe?" and r("itIT", 9, 14, 2, 8, 92) == "Boss! ma è l'ora del pisolino" and r("enUS", 9, 14, 2, 6, 35) == "Boss! but if only I had a key...",
      "after a conjunction: the template is lowercased, the article too, a German noun keeps its capital")
check(GR["frFR"].eval("NS.TemplateLabel(3)") == "Gare à ****" and GR["enUS"].eval("NS.TemplateLabel(6)") == "If only I had ****..."
      and GR["ruRU"].eval("NS.TemplateLabel(3)") == "Осторожно: ****" and GR["koKR"].eval("NS.TemplateLabel(12)") == "**** 찾아라",
      "the composer shows each template as it will read")
missing = []
for loc, X in GR.items():
    X.run("""BAD = {} for _, w in ipairs(NS.WordOrder) do for t = 1, #NS.Templates do
        if not NS.RenderPhrase(t, w, 0, 0, 0) or not NS.RenderPhrase(t, w, 2, t, w) then BAD[#BAD + 1] = t .. "/" .. w end end end""")
    if X.eval("#BAD") > 0: missing.append((loc, X.eval("BAD[1]")))
check(not missing, f"every template with every word renders in every language, alone and joined {missing or ''}")
check(GR["enUS"].eval("(function() local n = 0 for _, w in ipairs(NS.WordOrder) do for t = 1, 15 do if not select(2, NS.RenderPart(t, w)) and NS.Grammar.templates[t] then n = n + 1 end end end return n end)()") == 0,
      "English never falls back: every word has its form")
new = {113: "goblin", 114: "Scarlet Crusade", 126: "warrior", 131: "warlock", 153: "water", 207: "graveyard", 226: "danger", 227: "help", 228: "thanks"}
check(all(GR["enUS"].eval(f"NS.Words[{i}].text") == w for i, w in new.items()) and GR["frFR"].eval("NS.Words[131].text") == "démoniste"
      and GR["deDE"].eval("NS.Words[129].text") == "Druide" and GR["zhTW"].eval("NS.Words[114].text") == "血色十字軍",
      "13 new words: goblin, Scarlet Crusade, the six missing classes, water, graveyard, danger, help, thanks")
check(r("enUS", 9, 228) == "Thanks!" and r("frFR", 9, 228) == "Merci !" and r("deDE", 9, 228) == "Danke!", "'Thanks!' works in every language")
X = GR["frFR"]; Y = GR["enUS"]
X.advance(15); X.outbox(); X.move(700, -8800)
X.run("NS.Engrave(6, 35, 2, 3, 108)"); X.advance(1)
sent = [m for m in X.outbox() if m.startswith("N:")]
for m in sent: Y.deliver(m, X.full)
got = Y.eval("(function() for _, e in pairs(NS.db.msgs) do if e.w1 == 35 then return NS.RenderPhrase(e.t1, e.w1, e.c, e.t2, e.w2) end end end)()")
check(sent and sent[0].split(":")[9:14] == ["6", "35", "2", "3", "108"] and got == "If only I had a key... but be wary of the troll",
      "only indices travel: a French vestige reads with English grammar")
check(not any(c.errors() for c in GR.values()), "no Lua error")
