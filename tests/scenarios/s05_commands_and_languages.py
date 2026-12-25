"""English commands, the minimap button, translations, future words, flight paths."""
from harness import Client, ROOT, check
import contextlib, io
from scenarios.s04_atelier_and_sync import gen, tmp

print("19. Commands are English only")
V2 = Client("Chloe", seed=130)
V2.run("SIM.prints = {}; SlashCmdList.VESTIGES('detector')")
check("désactivé" in "\n".join(V2.lua.globals().SIM.prints.values()), "/vg detector toggles (labels stay localized)")
V2.run("SIM.prints = {}; SlashCmdList.VESTIGES('boussole')")
txt = "\n".join(V2.lua.globals().SIM.prints.values())
check("/vg stats" in txt and "/vg bilan" not in txt and "activé" not in txt, "no French alias: unknown word prints the help, with English commands")
check(not V2.errors(), "no runtime error")

print("20. Minimap button")
MB = Client("Mina", seed=140)
check(MB.eval("VestigesMinimapButton ~= nil and VestigesMinimapButton:IsShown()") == True, "button created and shown on login")
MB.run("_OPENED = 0; local o = NS.OpenComposer; NS.OpenComposer = function(...) _OPENED = _OPENED + 1 end")
MB.run('VestigesMinimapButton.__scripts.OnClick(VestigesMinimapButton, "LeftButton")')
check(MB.eval("_OPENED") == 1, "left-click opens the composer, like /vg")
MB.run('SIM.prints = {}; VestigesMinimapButton.__scripts.OnClick(VestigesMinimapButton, "RightButton")')
check(MB.eval("_OPENED") == 1 and "Gardien" in "\n".join(MB.lua.globals().SIM.prints.values()), "right-click prints the stats")
MB.run("SIM.cursor = {1000, 700}; VestigesMinimapButton.__scripts.OnDragStart(VestigesMinimapButton)")
MB.run("VestigesMinimapButton.__scripts.OnUpdate(VestigesMinimapButton, 0.01); VestigesMinimapButton.__scripts.OnDragStop(VestigesMinimapButton)")
check(abs(MB.eval("VestigesDB.settings.minimapAngle") - 90) < 1e-6, "dragging above the minimap saves angle 90 (top)")
MB.run("SlashCmdList.VESTIGES('minimap')")
check(MB.eval("VestigesMinimapButton:IsShown()") == False and MB.eval("VestigesDB.settings.minimap") == False, "/vg minimap hides it (saved)")
MB.run("SlashCmdList.VESTIGES('minimap')")
check(MB.eval("VestigesMinimapButton:IsShown()") == True, "/vg minimap shows it again")
MB.run('VestigesMinimapButton.__scripts.OnEnter(VestigesMinimapButton); VestigesMinimapButton.__scripts.OnLeave(VestigesMinimapButton)')
check(not MB.errors(), "tooltip and clicks: no runtime error")

print("21. Translations (every Forever client language)")
import re as _re
REF = Client("RefFR", seed=150)
counts = {k: REF.eval(f"#NS.{k}") for k in ["Templates", "Conjunctions", "Categories", "Words"]}
en_keys = list(Client("RefEN", locale="enUS", seed=151).lua.eval("NS.L").keys())
EN = Client("RefEN2", locale="enUS", seed=152)
def specs(txt): return sorted(_re.findall(r"%[+]?[ds]", txt))
for code, locale, sample, expect in [("de", "deDE", "(1, 1, 2, 3, 61)", "Feind voraus aber hütet euch vor dem tödlichen Sturz"),
                                     ("es", "esES", "(9, 1, 2, 9, 56)", "¡Enemigo! pero ¡huir!"),
                                     ("es", "esMX", "(10, 93, 0, 0, 0)", "¿Libro?"),
                                     ("it", "itIT", "(1, 1, 2, 3, 61)", "Nemico in vista ma attenzione alla caduta mortale"),
                                     ("pt", "ptBR", "(1, 10, 2, 12, 31)", "Inimigo raro à frente mas procure um tesouro"),
                                     ("ru", "ruRU", "(1, 1, 2, 3, 61)", "Враг впереди но осторожно: смертельное падение"),
                                     ("ko", "koKR", "(3, 10, 0, 0, 0)", "희귀 적 주의"),
                                     ("zhTW", "zhTW", "(1, 1, 2, 3, 61)", "前方有敵人，但是小心致命墜落")]:
    X = Client("T" + locale, locale=locale, seed=153)
    tr = X.lua.eval(f"NS.Translations.{code}")
    complete = (len(tr.templates) == counts["Templates"] and len(tr.conj) == counts["Conjunctions"]
                and len(tr.cats) == counts["Categories"]
                and sorted(tr.words.keys()) == sorted(REF.lua.eval("NS.WordOrder").values()))
    check(complete, f"{locale}: one entry per phrase-book index ({len(list(tr.words.keys()))} words)")
    bad = [k for k in tr.L.keys() if specs(tr.L[k]) != specs(EN.lua.eval(f"NS.L.{k}"))]
    missing = [k for k in en_keys if k != "ADDON" and tr.L[k] is None]
    check(not bad and not missing, f"{locale}: every UI string translated, same %d/%s as English {bad or ''}{missing or ''}")
    tbad = [i for i, v in enumerate(tr.templates.values(), 1) if v.count("%s") != 1]
    check(not tbad, f"{locale}: every template has exactly one %s {tbad or ''}")
    got = X.eval(f"NS.RenderPhrase{sample}")
    check(got == expect, f"{locale}: renders '{got}'")
    X.run("NS.OpenComposer(); NS.ComposerRefresh(); NS.Demo(); NS.PrintStats()")
    check(not X.errors(), f"{locale}: composer, popup and stats run cleanly")
ZH = Client("TzhTWpunct", locale="zhTW", seed=154)
check(ZH.eval("NS.RenderPhrase(9, 14, 2, 6, 35)") == "首領！但是要是有鑰匙就好了……"
      and "？，" not in ZH.eval("NS.RenderPhrase(10, 1, 2, 9, 55)"),
      "zhTW: no comma after a first part ending in ！ or ？")
check(ZH.eval("NS.RenderPhrase(1, 1, 2, 3, 61)") == "前方有敵人，但是小心致命墜落", "zhTW: comma kept otherwise")
# alignment: a shift of one index would garble every message, so check anchors
ANCHORS = {10: ["seltener Gegner", "enemigo raro", "nemico raro", "inimigo raro", "редкий враг", "희귀 적", "稀有敵人"],
           31: ["Schatz", "tesoro", "tesoro", "tesouro", "сокровище", "보물", "寶藏"],
           55: ["Vorsicht", "prudencia", "prudenza", "cautela", "осторожность", "신중함", "謹慎"],
           61: ["tödlicher Sturz", "caída mortal", "caduta mortale", "queda mortal", "смертельное падение", "치명적인 낙하", "致命墜落"],
           75: ["versteckter Durchgang", "pasaje oculto", "passaggio nascosto", "passagem secreta", "тайный проход", "숨겨진 통로", "隱密通道"],
           93: ["Buch", "libro", "libro", "livro", "книга", "책", "書"],
           94: ["Trogg", "trogg", "trogg", "trogg", "трогг", "트로그", "穴居人"],
           101: ["Harpyie", "arpía", "arpia", "harpia", "гарпия", "하피", "鷹身人"],
           112: ["Dämon", "demonio", "demone", "demônio", "демон", "악마", "惡魔"],
           152: ["Reittier", "montura", "cavalcatura", "montaria", "ездовое животное", "탈것", "坐騎"],
           205: ["Stufe zu hoch", "nivel demasiado alto", "livello troppo alto", "nível alto demais", "слишком высокий уровень", "너무 높은 레벨", "等級太高"]}
TR = REF.lua.eval("NS.Translations")
misaligned = [(i, c) for i, names in ANCHORS.items() for c, name in zip(["de", "es", "it", "pt", "ru", "ko", "zhTW"], names)
              if TR[c].words[i] != name]
check(not misaligned, f"every language aligned with the phrase book on 11 anchor words {misaligned or ''}")
DEk = Client("TdeK", locale="deDE", seed=161)
check(DEk.eval("NS.RenderPhrase(1, 1, 1, 8, 80)") == "Feind voraus und dann Zeit für die Freundschaft", "German: a noun template keeps its capital after a conjunction")
DT = Client("Detect", seed=170)
DT.run('NS.Fire("COMPASS", 120, 0.7)')
check(DT.eval("VestigesCompass:IsShown()") == True and DT.eval("VestigesCompass.arrow:IsShown()") == True,
      "detector: distance and arrow both show")
DT.run("SIM.prints = {}; SlashCmdList.VESTIGES('compass')")
check("/vg detector" in "\n".join(DT.lua.globals().SIM.prints.values()), "old 'compass' word is gone: help lists /vg detector")
CN = Client("TzhCN", locale="zhCN", seed=160)
check(CN.eval("NS.RenderPhrase(1, 1, 0, 0, 0)") == "Enemy ahead", "zhCN (no Forever client): falls back to English")

print("22. Atelier: retired Keeper vestiges are not Atelier additions")
OLD = """VestigesAtelierDB = { nextId = 80, moved = { s00001 = true }, removed = {}, added = {}, seeds = {
  { id = "s00001", map = 1429, x = 3164, y = 6437, t1 = 3, w1 = 10, c = 0, t2 = 0, w2 = 0 },
  { id = "s00014", map = 1426, x = 2200, y = 5300, t1 = 6, w1 = 78, c = 0, t2 = 0, w2 = 0 },
  { id = "s00049", map = 1413, x = 4600, y = 3900, t1 = 5, w1 = 9, c = 0, t2 = 0, w2 = 0 },
  { id = "s00090", map = 1429, x = 5000, y = 5000, t1 = 1, w1 = 1, c = 0, t2 = 0, w2 = 0 } } }
VestigesAtelierDB.added.s00049 = true"""
R = Client("Founder4", atelier=True, seed=180, pre_lua=OLD)
corr = R.eval("VestigesAtelier_BuildCorrections()")
check("s00014" not in corr and "s00049" not in corr, "retired seeds left in an old save are not listed as additions")
check(R.eval("NS.seeds['s00014']") is None and R.eval("NS.seeds['s00049']") is None and R.eval("VestigesAtelierDB.added.s00049") is None,
      "retired seeds are not previewed in game and lose their 'added' flag")
check("add s00090 " in corr and "move s00001 3164 6437" in corr and not R.errors(), "real additions and moves are kept")
buf = io.StringIO()
(tmp / "old.txt").write_text("move s00001 3164 6437\nadd s00014 1426 2200 5300 6 78 0 0 0\n", encoding="utf-8")
with contextlib.redirect_stdout(buf):
    gen.main(tmp / "old.txt", tmp / "Seeds3.lua")
s3 = (tmp / "Seeds3.lua").read_text(encoding="utf-8")
check("WARNING ignored: s00014" in buf.getvalue() and 'id = "s00014"' not in s3, "generator ignores a retired id pasted as an addition")

print("23. Future words: an older client reads them with a stand-in")
FW = Client("Old", seed=190)
check(FW.eval("NS.RenderPhrase(1, 120, 0, 0, 0)") == "Ennemi en vue", "unknown creature (block 101-125) reads as 'ennemi'")
check(FW.eval("NS.RenderPhrase(12, 230, 0, 0, 0)") == "Cherchez un mystère", "unknown idea (block 226-250) reads as 'mystère'")
check(FW.eval("NS.RenderPhrase(1, 3, 2, 3, 170)") == "Murloc en vue mais gare au butin", "unknown object as second word reads as 'butin'")
check(FW.eval("NS.RenderPhrase(1, 95, 0, 0, 0)") is None and FW.eval("NS.RenderPhrase(1, 251, 0, 0, 0)") is None
      and FW.eval("NS.RenderPhrase(1, 0, 0, 0, 0)") is None, "numbers outside every block are still refused")
def fmsg(mid, w1, w2=0, c=0, t2=0):
    return f"N:{mid}:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:{w1}:{c}:{t2}:{w2}:1780000000"
FW.deliver(fmsg("fw0001aa", 120), "Neo-Ysondre")
FW.deliver(fmsg("fw0002aa", 1, 120, 2, 3), "Neo-Ysondre")
FW.deliver(fmsg("fw0003aa", 97), "Neo-Ysondre")
FW.deliver(fmsg("fw0004aa", 300), "Neo-Ysondre")
check(FW.eval('NS.db.msgs["fw0001aa"] ~= nil') and FW.eval('NS.db.msgs["fw0002aa"] ~= nil'), "vestiges with a future creature word are kept, not dropped")
check(FW.eval('NS.db.msgs["fw0003aa"] == nil') and FW.eval('NS.db.msgs["fw0004aa"] == nil') and not FW.errors(),
      "gap (95-100) and out-of-range words are refused, without error")
check(FW.eval("#NS.WordOrder") == 127 and FW.eval("NS.WordOrder[95]") == 101, "the composer lists the 127 known words only, new ones after the old")
check(FW.eval('NS.Words[94].text') == "trogg" and FW.eval('NS.Words[94].cat') == 1, "'trogg' is a creature")
for loc in ("deDE", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhTW"):
    X = Client("Fw" + loc, locale=loc, seed=191)
    check(X.eval("NS.RenderPhrase(1, 120, 0, 0, 0)") == X.eval("NS.RenderPhrase(1, 1, 0, 0, 0)"), f"{loc}: stand-in uses the translated 'enemy'")

# a newer version adding word 101 (simulated): it shows in the creatures menu, after "trogg"
src = (ROOT / "Locales.lua").read_text(encoding="utf-8").replace(
    "local MORE_WORDS = {   -- v1.6.9\n", 'local MORE_WORDS = {   -- v1.6.9\n    [115] = {1, "satyre", "satyr"},\n', 1)
NW = Client("New", seed=192)
NW.lua.globals().SRC = src
NW.run('local fn = assert(loadstring(SRC, "@Locales.lua")); fn("Vestiges", NS)')
check(NW.eval("NS.RenderPhrase(1, 115, 0, 0, 0)") == "Satyre en vue" and NW.eval("#NS.WordOrder") == 128,
      "a future word added at 115 is listed and read normally")

print("24. Flight paths: nothing shows while flying")
TX = Client("Flyer", seed=200)
TX.deliver("N:fly00001:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:3:0:0:0:1780000000", "Neo-Ysondre")
TX.run("SIM.taxi = true"); TX.move(960, -8900); TX.clear_events(); TX.advance(1)
check(TX.eval('NS.db.msgs["fly00001"] ~= nil') and not [e for e in TX.events("COMPASS") if e[2] is not None],
      "no detector arrow on a flight path")
TX.move(902, -8900); TX.clear_events(); TX.advance(1)
check(len(TX.events("READ")) == 0 and TX.eval('NS.db.discovered["fly00001"] == nil'), "no popup and no discovery when flying over a vestige")
check(TX.eval("NS.Engrave(1, 4, 0, 0, 0)") is False, "no engraving on a flight path")
TX.run("SIM.taxi = false"); TX.clear_events(); TX.advance(1)
check(len(TX.events("READ")) == 1, "the vestige opens normally once landed")
TX.move(960, -8900); TX.run('NS.db.discovered["fly00001"] = nil'); TX.clear_events(); TX.advance(1)
check([e for e in TX.events("COMPASS") if e[2] is not None], "the arrow is back on foot")
check(not TX.errors(), "no Lua error")
