"""The compass, reading range, map-only seeds, the shipped Seeds.lua, discovery like a gathering node."""
from harness import Client, ROOT, check

print("12. Compass direction (map geometry) and diagnostics")
import math
V = Client("Vera", seed=81)
V.advance(15)
V.run("NS.AddMessage({id='dir0000001', author='Zed-Ysondre', map=1429, x=4200, y=6500, inst=0, wx=600, wy=-8900, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()})")      # vestige at the origin
def arrow(px, py, facing):
    """Arrow angle (deg, + = left of the nose) for a player at world (px, py) facing `facing` rad."""
    V.run(f"SIM.pos.x = {px}; SIM.pos.y = {py}; SIM.facing = {facing}; EVENTS = {{}}"); V.advance(1)
    ev = [e for e in V.events("COMPASS") if e[2] is not None]
    return math.degrees(ev[-1][3]) if ev else None
def norm(a): return (a + 180) % 360 - 180
a = arrow(640, -8900, 0)            # player 40 yd NORTH of it, facing north -> vestige is behind
check(abs(abs(norm(a)) - 180) < 0.01, f"vestige south, facing north -> behind ({norm(a):.0f} deg)")
a = arrow(560, -8900, 0)            # player south of it, facing north -> straight ahead
check(abs(norm(a)) < 0.01, f"vestige north, facing north -> ahead ({norm(a):.0f} deg)")
a = arrow(600, -8860, 0)            # player 40 yd further WEST -> vestige is EAST = right
check(abs(norm(a) + 90) < 0.01, f"vestige east, facing north -> right ({norm(a):.0f} deg)")
a = arrow(600, -8940, 0)            # player further EAST -> vestige is WEST = left
check(abs(norm(a) - 90) < 0.01, f"vestige west, facing north -> left ({norm(a):.0f} deg)")
a = arrow(560, -8900, math.pi / 2)  # facing WEST, vestige NORTH -> on the right
check(abs(norm(a) + 90) < 0.01, f"vestige north, facing west -> right ({norm(a):.0f} deg)")
a = arrow(560, -8900, math.pi)      # facing SOUTH, vestige NORTH -> behind
check(abs(abs(norm(a)) - 180) < 0.01, f"vestige north, facing south -> behind ({norm(a):.0f} deg)")
a = arrow(560, -8860, 3 * math.pi / 2)  # facing EAST, vestige NORTH-EAST... (dx east 40, dy north 40) -> 45 deg left
check(abs(norm(a) - 45) < 0.01, f"vestige NE, facing east -> 45 deg to the left ({norm(a):.0f} deg)")
d, src = V.lua.eval("(function() local a,b = NS.DirectionTo({map=1,x=0,y=0,wx=10,wy=0},{map=2,x=0,y=0,wx=0,wy=0}) return a..'|'..b end)()").split("|")
check(src == "world" and abs(float(d)) < 1e-9, "other map: falls back to world axes")
V.run("SIM.prints = {}; NS.Diagnose()")
out = "\n".join(V.lua.globals().SIM.prints.values())
check("taille de la carte" in out and "plus proche" in out and not V.errors(), "/vg where prints a diagnostic")
V.run("EVENTS = {}; NS.Demo()")
check(len(V.events("READ")) == 1 and not V.errors(), "/vg demo opens the discovery popup")
W2 = Client("Walt", seed=82)
W2.run('NS.Listen("BOOM", function() error("kaboom") end); NS.Fire("BOOM")')
check(any("kaboom" in p for p in W2.lua.globals().SIM.prints.values()), "listener errors are no longer swallowed (debug on)")

print("13. Smooth arrow and re-discovering your own vestige")
G = Client("Gwen", seed=91)
G.advance(15)
G.run("SIM.pos.x = 600; SIM.pos.y = -8900; SIM.facing = 0; NS.Engrave(1, 1, 0, 0, 0)")
G.run("EVENTS = {}"); G.advance(2)
check(len(G.events("READ")) == 0, "standing on your fresh vestige: no popup")
check(not [e for e in G.events("COMPASS") if e[2] is not None], "...and no compass pointing at your own feet")
G.run("SIM.pos.x = 560"); G.advance(1)       # 40 yd south: compass on, left reading range
check(not [e for e in G.events("COMPASS") if e[2] is not None], "the compass never hunts your own vestiges")
G.run("EVENTS = {}; SIM.pos.x = 603"); G.advance(1)
check(len(G.events("READ")) == 1, "walking back onto it opens the popup")
G.run("EVENTS = {}"); G.advance(20)
check(len(G.events("READ")) == 0, "...and only once while you stay in range")
# smooth arrow (on someone else's, undiscovered vestige 200 yd east of the origin)
G.run("NS.AddMessage({id='arrow00001', author='Zed-Ysondre', map=1429, x=4600, y=6500, inst=0, wx=600, wy=-9100, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()})")
G.run("SIM.pos.x = 560; SIM.pos.y = -9100; SIM.facing = 0"); G.advance(1)
comp = G.lua.globals().VestigesCompass
upd = comp.__scripts.OnUpdate
upd(comp, 0.06)
r0 = comp.arrow.__rot
G.run("SIM.facing = math.pi / 2")
upd(comp, 0.016)                              # one rendered frame later, no scan in between
r1 = comp.arrow.__rot
check(abs(r0 - 0) < 1e-6 and abs(r1 + math.pi / 2) < 1e-6, f"arrow follows a turn within one frame ({math.degrees(r0):.0f} -> {math.degrees(r1):.0f} deg)")
G.run("SIM.pos.x = 520")                      # walk 40 yd more: bearing/distance track the movement
upd(comp, 0.06)
check(comp.shownDist == 80, f"distance tracks movement between scans ({comp.shownDist} yd)")
G.run("SIM.pos.x = 560; NS.compassTarget = nil"); G.advance(0)
n_before = comp.arrow.__rot
upd(comp, 0.1)
check(comp.arrow.__rot == n_before, "no target: the fast loop does nothing")
check(not G.errors(), "no runtime error")

print("14. Reading range and compass lifetime")
P = Client("Pia", seed=95)
P.advance(15)
P.run("NS.AddMessage({id='abcdef1234', author='Zed-Ysondre', map=1429, x=4200, y=6500, inst=0, wx=600, wy=-8900, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()})")
def at(north_offset):
    P.run(f"SIM.pos.x = {600 - north_offset}; SIM.pos.y = -8900; EVENTS = {{}}"); P.advance(1)
    return ([e for e in P.events("COMPASS") if e[2] is not None], P.events("READ"))
comp, read = at(25)
check(comp and abs(comp[-1][2] - 25) < 0.6 and not read, "25 yd: compass, no popup")
comp, read = at(12)
check(not comp and not read, "12 yd: compass hidden (under 15), no popup yet (range 10)")
comp, read = at(8)
check(len(read) == 1, "8 yd: the popup opens")
comp, read = at(13)
check(not comp and not read, "13 yd: inside the re-arm margin, nothing flickers")
comp, read = at(20)
check(not comp and not read, "20 yd: re-armed, but no arrow: it is already discovered")
comp, read = at(6)
check(len(read) == 1, "walk up again: the popup reopens")
comp, read = at(190)
check(not comp, "already discovered: no arrow even at 190 yd")
P.run("NS.AddMessage({id='far0000001', author='Zed-Ysondre', map=1429, x=4200, y=6975, inst=0, wx=410, wy=-8900, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()})")
P.run('EVENTS = {}; NS.Listen("SENSED", function(e) table.insert(EVENTS, {"SENSED", e}) end)')
comp, read = at(0)                                   # new vestige 190 yd south
check(comp and abs(comp[-1][2] - 190) < 0.6 and len(P.events("SENSED")) == 1, "a new vestige 190 yd away: sensed, compass on")
P.run("SIM.pos.x = 600 - 600 - 10; EVENTS = {}"); P.advance(1)       # 250+ yd beyond it... (x = -10: 370 yd from it)
check(P.eval("NS.compassTarget and NS.compassTarget.id or 'none'") != "far0000001", "beyond 200 yd: that vestige is no longer tracked")
P2 = Client("Quin", seed=96)
P2.advance(15)
P2.run("NS.AddMessage({id='abcdef5678', author='Zed-Ysondre', map=1429, x=4200, y=6500, inst=0, wx=600, wy=-8900, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()}); NS.db.settings.popups = false")
P2.run("SIM.pos.x = 586; SIM.pos.y = -8900; EVENTS = {}"); P2.advance(1)
check(not [e for e in P2.events("COMPASS") if e[2] is not None] and not P2.events("READ"), "popups off: compass still hides under 15 yd")
P2.run("SIM.pos.x = 570; EVENTS = {}"); P2.advance(1)
comp_ui = P2.lua.globals().VestigesCompass
comp_ui.__scripts.OnUpdate(comp_ui, 0.06)
P2.run("SIM.pos.x = 588"); comp_ui.__scripts.OnUpdate(comp_ui, 0.06)
check(P2.eval("NS.compassTarget == nil") and not comp_ui.__shown, "fast loop hides the arrow as soon as you cross 15 yd")
check(not P.errors() and not P2.errors(), "no runtime error")

print("15. Map-only Keeper seeds (placed from map coordinates)")
MAPONLY = """local _, ns = ...
ns.SEED_VERSION = 2
ns.SEEDS = {
    { id = "s00010", map = 1429, x = 4400, y = 6000, t1 = 3, w1 = 10, c = 0, t2 = 0, w2 = 0 }, -- world 800, -9000
    { id = "s00011", map = 9999, x = 5000, y = 5000, t1 = 1, w1 = 1, c = 0, t2 = 0, w2 = 0 },  -- another map
    { id = "s00012", map = 1429, x = 4400, y = 6000, wx = 1, t1 = 1, w1 = 1 },                 -- half world coords: invalid
}
"""
M = Client("Mona", seeds_src=MAPONLY, seed=97)
M.advance(15)
check(M.eval('NS.seeds["s00010"] ~= nil and NS.seeds["s00012"] == nil'), "map-only seed loads, half-world seed rejected")
M.run("SIM.pos.x = 830; SIM.pos.y = -9000; EVENTS = {}"); M.advance(1)       # 30 yd north of it
c = [e for e in M.events("COMPASS") if e[2] is not None]
check(c and abs(c[-1][2] - 30) < 0.6, f"compass finds a map-only seed (~30 yd: {c and c[-1][2]})")
check(c and abs(abs((math.degrees(c[-1][3]) + 180) % 360 - 180) - 180) < 0.5, "...and points south to it")
M.run("SIM.pos.x = 805; EVENTS = {}"); M.advance(1)
r = M.events("READ")
check(len(r) == 1 and r[0][2]["id"] == "s00010", "walking onto it opens the popup")
M.run("SIM.pos.x = 830; EVENTS = {}"); M.advance(1)
comp_ui = M.lua.globals().VestigesCompass
M.run("wipe(NS.db.discovered)")
M.run("SIM.pos.x = 860; EVENTS = {}"); M.advance(1)
comp_ui.__scripts.OnUpdate(comp_ui, 0.06)
check(comp_ui.shownDist == 60, f"fast loop tracks distance to a map-only seed ({comp_ui.shownDist})")
for i in range(3):
    M.run(f"SIM.pos.x = {800 + i * 15}; SIM.pos.y = -9000; NS.Engrave(4, {i + 5}, 0, 0, 0)")
check(M.eval('NS.seeds["s00010"].retired') == True, "map-only seed retires when players engrave nearby")
check(M.eval("select(3, NS.Counts())") == 1, "stats: the other-map seed still counts, the retired one doesn't")
M.run("SIM.prints = {}; NS.Diagnose()")
check(not M.errors(), "diagnostic works with map-only seeds")
AT2 = Client("Founder2", seeds_src=MAPONLY, atelier=True, seed=98)
AT2.advance(15)
AT2.run("SIM.pos.x = 802; SIM.pos.y = -9000")
AT2.run("""
local orig = VestigesAPI.OpenComposer
VestigesAPI.OpenComposer = function(opts) _PLACE = opts.handler end
SlashCmdList.VESTIGESATELIER('')
VestigesAPI.OpenComposer = orig
SIM.prints = {}
""")
AT2.eval("_PLACE(9, 70, 0, 0, 0)")
txt = "\n".join(AT2.lua.globals().SIM.prints.values())
check("Careful" in txt, "Atelier warns when placing next to a map-only seed")
AT2.run("SlashCmdList.VESTIGESATELIER('check')")
exp = AT2.eval("VestigesAtelier_BuildExport(3)")
check('{ id = "s00010", map = 1429, x = 4400, y = 6000, t1 = 3' in exp and "wx" in exp, "export keeps map-only seeds map-only, Atelier ones with world coords")
R2 = Client("Reader2", seeds_src=exp, seed=99)
check(R2.eval('NS.seeds["s00010"] ~= nil and NS.seeds["s00012"] ~= nil'), "re-exported pack loads")
check(not AT2.errors() and not R2.errors() and not M.errors(), "no runtime error")

print("16. Shipped Seeds.lua and text quality")
S = Client("Ship", seed=111)
SE = Client("ShipEn", locale="enUS", seed=112)
src = (ROOT / "Seeds.lua").read_text(encoding="utf-8")
import re as _re
ids = _re.findall(r'id = "(s\d{5})"', src)
check(len(ids) == len(set(ids)) and len(ids) >= 50, f"{len(ids)} shipped seeds, ids unique")
check(S.eval("(function() local n=0 for _ in pairs(NS.seeds) do n=n+1 end return n end)()") == len(ids), "every shipped seed is valid and loaded")
check(S.eval("(function() for _,s in pairs(NS.seeds) do if s.wx then return false end end return true end)()"), "generated seeds are map-only (placed by the addon)")
bad = S.eval("""(function() local out = {} for id, s in pairs(NS.seeds) do
    for _, loc in ipairs({0}) do local p = NS.RenderPhrase(s.t1,s.w1,s.c,s.t2,s.w2)
        if not p or p:find("^%l") or p:find("^\\195[\\160-\\191]") then out[#out+1] = id end end end
    return table.concat(out, ",") end)()""")
check(bad == "", f"every French phrase starts with a capital ({bad or 'ok'})")
bad_en = SE.eval("""(function() local out = {} for id, s in pairs(NS.seeds) do
    local p = NS.RenderPhrase(s.t1,s.w1,s.c,s.t2,s.w2) if not p or p:find("^%l") then out[#out+1] = id end end
    return table.concat(out, ",") end)()""")
check(bad_en == "", "every English phrase starts with a capital")
check(S.eval('NS.RenderPhrase(10, 38, 0, 0, 0)') == "Épée ?" and S.eval('NS.RenderPhrase(2, 9, 0, 0, 0)') == "Pas d'ennemi élite en vue" and S.eval('NS.Capitalize("à bientôt")') == "À bientôt", "accented capitals and French elision")
check(S.eval('NS.RenderPhrase(1, 3, 2, 3, 12)') == "Murloc en vue mais gare à l'embuscade", "conjunction still lowercases the next template")
check(not S.errors() and not SE.errors(), "no runtime error")

print("17. Discovery like a gathering node")
K = Client("Kim", seeds_src=MAPONLY, seed=121)
K.run("SIM.pos.x = 2000")                                          # start far away
K.advance(15)
K.run("EVENTS = {}")
K.run('NS.Listen("SENSED", function(e) table.insert(EVENTS, {"SENSED", e}) end)')
check(not K.eval('NS.ShownOnMap(NS.seeds["s00010"], true)'), "undiscovered vestige is not on the world map at all")
K.run("SIM.pos.x = 1020; SIM.pos.y = -9000"); K.advance(1)          # 220 yd away
check(len(K.events("SENSED")) == 0, "220 yd: nothing yet")
K.run("SIM.pos.x = 990"); K.advance(1)                               # 190 yd away
check(len(K.events("SENSED")) == 1, "coming within 200 yd: you sense it")
K.run("SIM.pos.x = 850"); K.advance(2)
check(len(K.events("SENSED")) == 1, "...only once")
check(not K.eval('NS.ShownOnMap(NS.seeds["s00010"], true)'), "sensing does not reveal it on the map")
K.run("SIM.pos.x = 805"); K.advance(1)
reads = K.events("READ")
check(len(reads) == 1 and reads[0][3] == True, "reading it: flagged as a NEW discovery")
check(K.eval("NS.DiscoveredCount()") == 1, "discovery counter = 1")
check(K.eval('NS.ShownOnMap(NS.seeds["s00010"], true)'), "now it appears on the world map")
check(K.eval('VestigesDB.discovered["s00010"] ~= nil'), "discovery is saved (survives /reload)")
K.run("SIM.pos.x = 830; EVENTS = {}"); K.advance(1)
K.run("SIM.pos.x = 805"); K.advance(1)
reads = K.events("READ")
check(len(reads) == 1 and reads[0][3] == False and not K.events("SENSED"), "second visit: popup again, not 'new', no sense message")
K.run("SIM.pos.x = 830; NS.Engrave(1, 2, 0, 0, 0)")
mine = K.eval("(function() for id, e in pairs(NS.db.msgs) do if e.author == NS.Me() then return id end end end)()")
check(K.eval(f'NS.ShownOnMap(NS.db.msgs["{mine}"], true)') and K.eval("NS.DiscoveredCount()") == 1, "own vestiges: on the map, never counted as discoveries")
K.run('NS.AddMessage({id="zzzz000001", author="Far-Ysondre", map=1429, x=100, y=100, inst=0, wx=99999, wy=99999, t1=1,w1=1,c=0,t2=0,w2=0, ts=GetServerTime()})')
check(not K.eval('NS.ShownOnMap(NS.db.msgs["zzzz000001"], true)'), "someone else's vestige across the map stays hidden")
check(K.eval('NS.ShownOnMap({kind="death", map=1, x=1, y=1}, true)') and not K.eval('NS.ShownOnMap({kind="death", map=1, x=1, y=1}, false)'), "graves follow the graves setting")
K.run("NS.Prune(); NS.Demo()")
check(K.eval('VestigesDB.discovered["s00010"] ~= nil') and not K.errors(), "prune keeps discoveries; demo shows the 'new' popup; no error")

print("World map steles, and the addon's own pictures")
import re
P = Client("Pia", seed=93)
P.advance(15)
P.run("""
    PIN = setmetatable({ Icon = CreateFrame(), Halo = CreateFrame() }, { __index = VestigesMapPinMixin })
    PIN.SetPosition = function() end
    PIN.SetSize = function(self, w) self.size = w end
    PIN.Icon.SetTexture = function(self, t) self.tex = t end
    PIN.Icon.SetAlpha = function(self, a) self.alpha = a end
    PIN.Icon.SetVertexColor = function(self, r, g, b) self.color = r .. " " .. g .. " " .. b end
    function LOOK(id, more)   -- the same pin every time, as the map recycles them
        local e = { id = id, kind = "msg", x = 1, y = 1, author = "Zed-Ysondre", score = 0 }
        for k, v in pairs(more or {}) do e[k] = v end
        PIN:OnAcquired(e)
        return table.concat({ PIN.Icon.tex:match("[^\\\\]+$"), PIN.size, PIN.Icon.alpha, PIN.Icon.color, tostring(PIN.Halo:IsShown()) }, "|")
    end
    for _, id in ipairs({ "look000001", "look000002" }) do NS.db.discovered[id] = 1 end
    NS.db.hidden["look000002"] = 1
""")
def look(args): return P.eval(f"LOOK({args})").split("|")
plain, best = look("'look000001'"), look("'look000001', {score = 3}")
check(plain[0] == "stele-32.tga" and plain[1:3] == ["18", "1"] and plain[4] == "false", "a vestige is a stele, without a halo")
check(best[1] == "22" and best[3] == plain[3] and best[4] == "true", "a well-rated one is bigger, with a halo")
keeper = look("'look000001', {seed = true, author = 'SEED'}")
check(keeper[3] != plain[3] and keeper[4] == "false", "the Keeper's have their own color, and the halo is gone from the recycled pin")
hidden = look("'look000002', {score = 5}")
check(hidden[2] == "0.45" and hidden[4] == "false", "one you hid is faded, whatever its score")
grave = look("'look000003', {kind = 'death', class = 'MAGE'}")
check(grave[0] == "UI-TargetingFrame-Skull" and grave[1] == "12" and grave[4] == "false", "a death keeps its skull, without a halo")
check(look("'look000001'") == plain and not P.errors(), "a pin that showed a death shows a vestige properly again")
used = set()
for path in [*ROOT.glob("*.lua"), *ROOT.glob("*.xml"), ROOT / "Vestiges.toc"]:
    used |= set(re.findall(r"Media\\+([\w.-]+)", path.read_text(encoding="utf-8")))
media = {f.stem: f for f in (ROOT / "Media").glob("*.tga")}
check(used and {u.removesuffix(".tga") for u in used} == set(media), f"every picture the addon names exists, and none is left over ({len(media)})")
def plain_tga(f):       # what the game reads: uncompressed, 32 bits, sides a power of two
    d = f.read_bytes(); w, h = d[12] + 256 * d[13], d[14] + 256 * d[15]
    return d[2] == 2 and d[16] == 32 and w & (w - 1) == 0 and h & (h - 1) == 0 and len(d) >= 18 + w * h * 4
check(all(plain_tga(f) for f in media.values()), "every picture is in a format the game reads")

print("Right clicks on the map's pins, and the map opened in combat")
M = Client("Mona", seed=94)
M.advance(15)
M.run("""
    for _, id in ipairs({ "pin0000001", "pin0000002" }) do
        NS.AddMessage({ id = id, author = "Zed-Ysondre", map = 1429, x = 4200, y = 6500, inst = 0, wx = 9000, wy = 9000,
            t1 = 1, w1 = 1, c = 0, t2 = 0, w2 = 0, ts = GetServerTime() })
        NS.db.discovered[id] = 1
    end
    NS.db.hidden["pin0000002"] = 1
    BLOCKED, PINS = 0, {}
    SIM.map = {
        GetMapID = function() return 1429 end,
        RemoveAllPinsByTemplate = function() PINS = {} end,
        AcquirePin = function(_, _, e)      -- the order of the game's own AcquirePin
            local pin = setmetatable({ Icon = CreateFrame(), Halo = CreateFrame() }, { __index = VestigesMapPinMixin })
            pin.SetPosition, pin.SetSize = function() end, function() end
            pin.SetPassThroughButtons = function(self, ...)
                if InCombatLockdown() then BLOCKED = BLOCKED + 1 else self.through = table.concat({ ... }, ",") end
            end
            pin:OnAcquired(e)
            pin:CheckMouseButtonPassthrough("RightButton")
            PINS[e.id] = pin
        end,
    }
    WorldMapFrame:Show()
""")
def refreshed():
    M.run('NS.Fire("DATA_CHANGED", 1429)'); M.advance(1)
refreshed()
check(M.eval('PINS["pin0000001"].through') == "RightButton", "a right click on a vestige goes through to the map (zoom out)")
check(M.eval('PINS["pin0000002"].through') == "", "on a hidden one it stays on the pin, which shows it again")
M.run("SIM.combat = true"); refreshed()
check(M.eval('BLOCKED') == 0 and M.eval('PINS["pin0000001"] ~= nil'), "in combat the pins are placed without the call the game refuses")
M.run('SIM.combat = false; SIM.Fire("PLAYER_REGEN_ENABLED")'); M.advance(1)
check(M.eval('PINS["pin0000001"].through') == "RightButton" and not M.errors(), "...and get their right clicks when the fight ends")
