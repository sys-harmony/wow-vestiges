"""Offline end-to-end tests for Vestiges: several simulated clients in
separate Lua 5.1 runtimes, exchanging addon messages through Python."""
import sys, random, pathlib
from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parent.parent / "Vestiges"
STUB = (pathlib.Path(__file__).parent / "wowstub.lua").read_text()
# The addon's Lua files in the order the game loads them: the TOC is the source of truth.
# XML files are left out: the stub creates their frames and mixins itself.
FILES = [line.strip() for line in (ROOT / "Vestiges.toc").read_text(encoding="utf-8").splitlines()
         if line.strip().endswith(".lua") and not line.startswith("#")]
ATELIER = ROOT.parent / "Vestiges_Atelier" / "Atelier.lua"

failures = 0
def check(cond, label):
    global failures
    print(("  ok   " if cond else "  FAIL ") + label)
    if not cond:
        failures += 1

class Client:
    def __init__(self, name, locale="frFR", modern=False, seed=1, seeds_src=None, atelier=False, keep_delays=False, pre_lua=None):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        self.name = name
        self.lua.execute(STUB)
        self.lua.execute(f'SIM.name = "{name}"; SIM.locale = "{locale}"; SIM.modernDropdown = {str(modern).lower()}; math.randomseed({seed})')
        self.lua.execute("NS = { debug = true }")
        for f in FILES:
            src = (ROOT / f).read_text(encoding="utf-8")
            if f == "Seeds.lua" and seeds_src is not None:
                src = seeds_src
            self.lua.globals().SRC = src
            self.lua.execute(f'local fn = assert(loadstring(SRC, "@{f}")); fn("Vestiges", NS)')
        if atelier:
            self.lua.globals().SRC = ATELIER.read_text(encoding="utf-8")
            self.lua.execute('local fn = assert(loadstring(SRC, "@Atelier.lua")); fn("Vestiges_Atelier", {})')
        if not keep_delays:   # older sections test propagation, not the anti-tracking delay
            self.lua.execute("NS.OWN_DELAY = { msg = { 0, 0 }, death = { 0, 0 } }")
        if pre_lua:   # saved variables as left by an earlier session
            self.lua.execute(pre_lua)
        self.lua.execute('SIM.Fire("ADDON_LOADED", "Vestiges")')
        if atelier:
            self.lua.execute('SIM.Fire("ADDON_LOADED", "Vestiges_Atelier")')
        self.lua.execute('SIM.Fire("PLAYER_LOGIN"); SIM.Fire("PLAYER_ENTERING_WORLD")')
        self.lua.execute("EVENTS = {}")
        for ev in ["READ", "COMPASS", "GRAVE", "NEW_REMOTE"]:
            self.lua.execute(f'NS.Listen("{ev}", function(a, b) table.insert(EVENTS, {{"{ev}", a, b}}) end)')

    @property
    def full(self): return f"{self.name}-Ysondre"
    def run(self, code): return self.lua.execute(code)
    def eval(self, code): return self.lua.eval(code)
    def advance(self, s): self.lua.globals().SIM.Advance(s)
    def outbox(self): return list(self.lua.globals().SIM.TakeOutbox().values())
    def deliver(self, msg, sender):
        self.lua.globals().SIM.Fire("CHAT_MSG_ADDON", "VESTIGES1", msg, "CHANNEL", sender)
    def events(self, kind):
        return [e for e in self.lua.globals().EVENTS.values() if e[1] == kind]
    def clear_events(self): self.run("EVENTS = {}")
    def move(self, x, y):
        self.run(f"SIM.pos.x = {x}; SIM.pos.y = {y}")
    def errors(self):
        return [p for p in self.lua.globals().SIM.prints.values() if "ff5555" in p]

def network_step(clients, seconds=1.0, rounds=30):
    """Advance everyone and broadcast outboxes until quiet."""
    total = 0
    for _ in range(rounds):
        for c in clients:
            c.advance(seconds)
        sent = False
        for c in clients:
            for m in c.outbox():
                total += 1
                sent = True
                for other in clients:
                    if other is not c:
                        other.deliver(m, c.full)
        if not sent and all(c.eval("#SIM.outbox") == 0 for c in clients):
            pass
    return total

print("1. Loading (syntax + init)")
A = Client("Alice", seed=11)
B = Client("Bob", locale="enUS", seed=22)
check(not A.errors() and not B.errors(), "both clients load without runtime errors")
A.advance(15); B.advance(15)
check(A.eval("SIM.joined") and B.eval("SIM.joined"), "channel joined after the delayed join")

print("2. Engraving and propagation")
ok = A.eval("NS.Engrave(1, 3, 2, 3, 12)")
check(ok, "Alice engraves 'murloc ahead but beware of ambush'")
check(A.eval("NS.RenderPhrase(1,3,2,3,12)") == "Murloc en vue mais gare à l'embuscade", "French rendering")
check(B.eval("NS.RenderPhrase(1,3,2,3,12)") == "Murloc ahead but be wary of the ambush", "English rendering, same indices")
sent = network_step([A, B], 1.0, 5)
check(B.eval("(function() local n=0 for _ in pairs(NS.db.msgs) do n=n+1 end return n end)()") == 1, "Bob received the vestige")
check(len(B.events("NEW_REMOTE")) == 1, "NEW_REMOTE fired once on Bob")

check(A.eval("NS.RenderPhrase(1,3,1,9,26)") == "Murloc en vue et puis Horde !", "a word keeps its capital after a conjunction")
print("3. Anti-spoofing and validation")
mid = A.eval("(next(NS.db.msgs))")
forged = A.eval(f'NS.EncodeMessage(NS.db.msgs["{mid}"])').replace(mid, "zzzzzz9999")
B.deliver(forged, "Mallory-Ysondre")
check(B.eval('NS.db.msgs["zzzzzz9999"] == nil'), "forged author rejected")
bad = ["N:abc", "N:" + ":".join(["x"] * 14), "V:abcdef:5", "Q:1:2", "N:abcdef12:A-B:1:1:1:0:0:0:99:1:0:0:0:1",
       "N:abcdef12:A-B:1:1:1:0:0:0:1:1:0:3:0:1", "x" * 300, "", "R:ABCDEFGH:A-B:1:1:1:0:0:0:1:1:0:0:0:1"]
check(all(B.eval(f'NS.Decode([[{s}]]) == nil') for s in bad), "malformed payloads rejected")
random.seed(5)
crashed = False
for _ in range(2000):
    s = "".join(random.choice("NRDEVQ:-0123456789abcA ") for _ in range(random.randint(0, 60)))
    try:
        B.lua.globals().NS.Decode(s)
    except Exception:
        crashed = True
check(not crashed, "2000 fuzzed payloads: no crash")

print("4. Votes")
B.run(f'NS.Vote("{mid}", 1)')
network_step([A, B], 1.0, 3)
check(A.eval(f'NS.db.msgs["{mid}"].score') == 1, "Alice sees Bob's appraisal (+1)")
B.run(f'NS.Vote("{mid}", 1)')
check(len(B.outbox()) == 0, "double vote not re-sent")
A.run(f'NS.Vote("{mid}", -1)')
check(A.eval(f'NS.db.msgs["{mid}"].score') == 0, "author's own vote recorded locally")

import math
print("5. Discovery: compass then popup")
B.run("wipe(NS.db.discovered)")   # Bob read it on arrival (he stood on it): forget, so it is treasure again
B.move(600 + 40, -8900)  # player 40 yd north of the vestige
B.clear_events(); B.advance(1)
comp = [e for e in B.events("COMPASS") if e[2] is not None]
check(comp and abs(comp[-1][2] - 40) < 0.5, "compass shows ~40 yd")
check(comp and abs(abs(comp[-1][3]) - math.pi) < 1e-6, "arrow points behind when vestige is south")
B.move(600, -8900 + 40)  # 40 yd east (west axis negative => target is west of player)
B.clear_events(); B.advance(1)
comp = [e for e in B.events("COMPASS") if e[2] is not None]
import math
check(comp and abs(comp[-1][3] - (-math.pi / 2)) < 1e-6, "arrow turns right when vestige is east")
B.move(603, -8900)
B.run("wipe(NS.db.read)")
B.clear_events(); B.advance(1)
check(len(B.events("READ")) == 1, "popup when within reading range")
B.clear_events(); B.advance(30)
check(len(B.events("READ")) == 0, "no repeated popup for 15 minutes")
check(len(A.events("READ")) == 0, "author never gets a popup for own vestige")

print("6. Gossip sync for a newcomer")
C = Client("Carol", seed=33)
D = Client("Dave", seed=44)
# Dave also knows the message (simulate being online earlier)
D.deliver(A.eval(f'NS.EncodeMessage(NS.db.msgs["{mid}"])'), A.full)
clients = [A, B, C, D]
total = network_step(clients, 1.0, 40)
check(C.eval(f'NS.db.msgs["{mid}"] ~= nil'), "Carol learned the vestige via sync")
relays = total
check(relays < 25, f"sync stays quiet ({relays} messages for 4 clients)")

print("7. Deaths & mass grave")
for i, (n, dx) in enumerate([("Eve", 2), ("Finn", 5), ("Gus", 8), ("Hal", 11)]):
    e = Client(n, seed=100 + i)
    e.advance(15); e.move(700 + dx, -8800)
    e.run('SIM.Fire("PLAYER_DEAD")')
    e.advance(2)
    for m in e.outbox():
        B.deliver(m, e.full)
B.move(700, -8800)
B.clear_events(); B.advance(1)
check(len(B.events("GRAVE")) == 1 and B.events("GRAVE")[0][2] == 4, "mass grave warning with 4 deaths")

print("8. Author cap, pruning, restrictions")
for i in range(14):
    A.run("NS.Engrave(4, 47, 0, 0, 0)")
mine = A.eval('(function() local n=0 for _,e in pairs(NS.db.msgs) do if e.author==NS.Me() then n=n+1 end end return n end)()')
check(mine == 12, f"per-author cap enforced ({mine})")
A.run('for _,e in pairs(NS.db.msgs) do e.ts = e.ts - 30*86400 end; NS.Prune()')
check(A.eval("next(NS.db.msgs) == nil"), "expired vestiges pruned")
A.outbox()
A.run("SIM.inInstance = true")
r = A.eval("NS.Engrave(1, 1, 0, 0, 0)")
A.advance(3)
check(not r and len(A.outbox()) == 0, "nothing engraved or sent inside an instance")
A.run("SIM.inInstance = false; SIM.trial = true")
check(not A.eval("NS.Engrave(1, 1, 0, 0, 0)"), "trial accounts cannot engrave")
A.run("SIM.trial = false")
check(len(A.eval("NS.EncodeMessage({id='abcdefghij',author=string.rep('x',24)..'-'..string.rep('y',30),map=99999,x=10000,y=10000,inst=99999,wx=-99999,wy=-99999,t1=15,w1=90,c=10,t2=15,w2=90,ts=2147483647})")) <= 255,
      "worst-case message fits in 255 bytes")

print("9. UI paths")
for modern in (False, True):
    U = Client("Uma", modern=modern, seed=7)
    U.run("NS.OpenComposer(); NS.ComposerRefresh()")
    U.run('NS.Fire("READ", {id="abcdefgh", author="Bob-Ysondre", t1=1, w1=1, c=0, t2=0, w2=0, ts=GetServerTime()-120, score=2})')
    U.run('NS.Fire("COMPASS", 33, 0.5); NS.Fire("GRAVE", 5)')
    U.run('VestigesMapPinMixin.Icon = CreateFrame(); VestigesMapPinMixin.SetPosition = function() end; VestigesMapPinMixin.SetSize = function() end')
    U.run('VestigesMapPinMixin:OnAcquired({kind="msg", x=4200, y=6500, t1=1,w1=1,c=0,t2=0,w2=0, author="A-B", ts=1, score=4}); VestigesMapPinMixin:OnMouseEnter()')
    U.run('VestigesMapPinMixin:OnAcquired({kind="death", x=1, y=1, class="MAGE", author="A-B", ts=1, lvl=3}); VestigesMapPinMixin:OnMouseEnter()')
    U.run('SlashCmdList.VESTIGES("stats"); SlashCmdList.VESTIGES("help"); SlashCmdList.VESTIGES("detector")')
    check(not U.errors(), f"composer/popup/pins/slash run cleanly ({'modern dropdown' if modern else 'fallback picker'})")


print("10. Keeper seeds (shipped vestiges)")
FIXTURE = """local _, ns = ...
ns.SEED_VERSION = 1
ns.SEEDS = {
    { id = "s00001", map = 1429, x = 4400, y = 5500, inst = 0, wx = 1000, wy = -9000, t1 = 12, w1 = 75, c = 0, t2 = 0, w2 = 0 },
    { id = "s00002", map = 1429, x = 4400, y = 5000, inst = 0, wx = 1200, wy = -9000, t1 = 9, w1 = 67, c = 0, t2 = 0, w2 = 0 },
    { id = "bad",    map = 1429, x = 1, y = 1, inst = 0, wx = 0, wy = 0, t1 = 99, w1 = 1 },
}
"""
S1 = Client("Sam", seeds_src=FIXTURE, seed=51)
S2 = Client("Tia", seeds_src=FIXTURE, seed=52)
S1.advance(15); S2.advance(15)
check(S1.eval("(function() local n=0 for _ in pairs(NS.seeds) do n=n+1 end return n end)()") == 2, "2 valid seeds loaded, invalid one dropped")
check(S1.eval("select(3, NS.Counts())") == 2, "/vg stats counts Keeper vestiges separately")
S1.move(1000, -9000); S1.clear_events(); S1.advance(1)
reads = S1.events("READ")
check(len(reads) == 1 and reads[0][2]["seed"] == True, "walking on a seed opens the popup")
check(S1.eval("(NS.MapDigest(1429))") == 0, "seeds excluded from the sync digest")
S3 = Client("Ugo", seeds_src=FIXTURE, seed=53)
S3.advance(15)
traffic = []
for _ in range(40):
    for c in (S1, S2, S3): c.advance(1)
    for c in (S1, S2, S3):
        for m in c.outbox():
            traffic.append(m)
            for o in (S1, S2, S3):
                if o is not c: o.deliver(m, c.full)
check(not any("s0000" in m for m in traffic), "seeds never travel on the network")
S1.run('NS.Vote("s00001", -1)')
S1.advance(2)
check(len(S1.outbox()) == 0, "seed votes stay local")
check(S1.eval('NS.IsHidden(NS.seeds["s00001"])'), "disparaged seed hidden for that player (undoable)")
check(not S2.eval('NS.IsHidden(NS.seeds["s00001"])'), "...but still shown for others")
forged = "N:s00002:Mal-Ysondre:1429:1:1:0:0:0:1:1:0:0:0:1"
S2.deliver(forged, "Mal-Ysondre")
check(S2.eval('NS.seeds["s00002"].author') == "SEED" and S2.eval('NS.db.msgs["s00002"] == nil'), "network message can't hijack a seed id")
S2.move(1200 + 10, -9000)
for i in range(3):
    S2.run(f"SIM.pos.x = {1210 + i * 5}; NS.Engrave(1, {i + 1}, 0, 0, 0)")
check(S2.eval('NS.seeds["s00002"].retired') == True, "seed retires once 3 player vestiges are nearby")
check(S2.eval('NS.seeds["s00001"].retired') == None, "distant seed stays")

print("11. Atelier (founder workshop)")
AT = Client("Founder", seeds_src=FIXTURE, atelier=True, seed=61)
AT.advance(15)
check(not AT.errors(), "Atelier loads on top of Vestiges")
check(AT.eval("#VestigesAtelierDB.seeds") == 2 and AT.eval("VestigesAtelierDB.nextId") == 3, "shipped pack imported, ids continue at s00003")
AT.move(3000, -7000)
# place 2 seeds through the same function the composer calls
AT.run("""
local function grab(opts) _PLACE = opts.handler end
local orig = VestigesAPI.OpenComposer
VestigesAPI.OpenComposer = function(opts) grab(opts) end
SlashCmdList.VESTIGESATELIER('')
VestigesAPI.OpenComposer = orig
""")
check(AT.eval("_PLACE(4, 75, 0, 0, 0)") == True, "seed placed where the founder stands")
check(AT.eval('VestigesAtelierDB.seeds[3].id') == "s00003", "stable sequential id")
check(AT.eval('NS.seeds["s00003"] ~= nil'), "live preview in the main addon")
AT.run("SIM.pos.x = 3010")
AT.eval("_PLACE(9, 70, 0, 0, 0)")
AT.run("SIM.prints = {}")
AT.run("SlashCmdList.VESTIGESATELIER('check')")
txt = "\n".join(AT.lua.globals().SIM.prints.values())
check("trop proches" in txt, "check flags seeds placed too close")
AT.run("SlashCmdList.VESTIGESATELIER('go 3')")
check(AT.eval("SIM.waypoint and SIM.waypoint.map") == 1429, "go N sets a map waypoint")
AT.run("SlashCmdList.VESTIGESATELIER('del 1')")
check(AT.eval('NS.seeds["s00001"] == nil') and AT.eval("#VestigesAtelierDB.seeds") == 3, "delete removes from pack and preview")
export = AT.eval("VestigesAtelier_BuildExport(42)")
AT.run("SlashCmdList.VESTIGESATELIER('export')")
check(not AT.errors(), "export window builds")
R = Client("Reader", seeds_src=export, seed=71)
ids = sorted(R.eval("(function() local t={} for id in pairs(NS.seeds) do t[#t+1]=id end table.sort(t) return table.concat(t, ',') end)()").split(","))
check(ids == ["s00002", "s00003", "s00004"], f"exported Seeds.lua loads in a fresh client ({ids})")
check(R.eval("NS.SEED_VERSION") == 42, "export carries its version")
AT.eval("_PLACE(1, 1, 0, 0, 0)")
check(AT.eval('VestigesAtelierDB.seeds[#VestigesAtelierDB.seeds].id') == "s00005", "deleted ids are never reused")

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
check("Attention" in txt, "Atelier warns when placing next to a map-only seed")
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

print("18. Atelier: deplacer, annuler, corrections, generateur")
import importlib.util, tempfile, contextlib, io
spec = importlib.util.spec_from_file_location("gen_seeds", ROOT.parent / "tools" / "gen_seeds.py")
gen = importlib.util.module_from_spec(spec); spec.loader.exec_module(gen)

def world_for(mx, my):
    """world position (x north, y west) matching map coordinates in the stub's 5000x4000 map"""
    return 600 + (0.65 - my) * 4000, (0.42 - mx) * 5000 - 8900

F = Client("Founder3", atelier=True, seed=123)
F.advance(15)
check(not F.errors(), "Atelier loads on the real Seeds.lua")
n_before = F.eval("#VestigesAtelierDB.seeds")
wx_, wy_ = world_for(0.3080, 0.6470)
F.run(f"SIM.pos.x = {wx_ + 30}; SIM.pos.y = {wy_}; SIM.prints = {{}}")
old_y = F.eval("VestigesAtelierDB.seeds[1].y")
F.run("SlashCmdList.VESTIGESATELIER('move 1')")
new = F.eval("VestigesAtelierDB.seeds[1]")
check(F.eval("VestigesAtelierDB.seeds[1].id") == "s00001" and F.eval("VestigesAtelierDB.seeds[1].wx") is None,
      "move N: same id, map-only position")
check(F.eval("VestigesAtelierDB.seeds[1].y") != old_y and F.eval('NS.seeds["s00001"].y') == F.eval("VestigesAtelierDB.seeds[1].y"),
      "move N: the live preview follows")
check(F.eval("VestigesAtelierDB.seeds[1].t1") == F.eval('NS.seeds["s00001"].t1') and F.eval('VestigesAtelierDB.moved["s00001"]') == True,
      "phrase kept, seed flagged as corrected")
F.run("SlashCmdList.VESTIGESATELIER('undo')")
check(F.eval("VestigesAtelierDB.seeds[1].y") == old_y and F.eval('VestigesAtelierDB.moved["s00001"]') is None,
      "undo restores the previous position and the flag")
F.run("SlashCmdList.VESTIGESATELIER('move')")   # no number: nearest seed on the map
check(F.eval("VestigesAtelierDB.seeds[1].y") != old_y, "move without a number takes the nearest vestige")
F.run(f"SIM.pos.x = {wx_ + 600}; SIM.prints = {{}}")
F.run("SlashCmdList.VESTIGESATELIER('move 1')")
msg = "\n".join(F.lua.globals().SIM.prints.values())
check("Trop loin" in msg and not F.errors(), "move refuses a vestige 600 yd away (probably a wrong number)")
F.run(f"SIM.pos.x = {wx_ + 600}; SIM.pos.y = {wy_}")

# suppression, ajout, then the corrections file round-trips through the generator
F.run("SlashCmdList.VESTIGESATELIER('del 2')")
F.run("SIM.pos.x = 700; SIM.pos.y = -8000")
F.run("""
local orig = VestigesAPI.OpenComposer
VestigesAPI.OpenComposer = function(opts) _PLACE = opts.handler end
SlashCmdList.VESTIGESATELIER('')
VestigesAPI.OpenComposer = orig
""")
F.eval("_PLACE(9, 70, 0, 0, 0)")
new_id = F.eval("VestigesAtelierDB.seeds[#VestigesAtelierDB.seeds].id")
corr = F.eval("VestigesAtelier_BuildCorrections()")
check("deplace s00001 " in corr and "retire s00002" in corr and f"ajout {new_id} " in corr,
      "corrections text lists the move, the removal and the addition")
tmp = pathlib.Path(tempfile.mkdtemp())
(tmp / "corrections.txt").write_text(corr, encoding="utf-8")
buf = io.StringIO()
try:
    with contextlib.redirect_stdout(buf):
        gen.main(tmp / "corrections.txt", tmp / "Seeds.lua")
except SystemExit:
    check(False, "generator accepts the Atelier corrections: " + buf.getvalue().strip()[:200])
    sys.exit(1)
out_src = (tmp / "Seeds.lua").read_text(encoding="utf-8")
G = Client("Reader3", seeds_src=out_src, seed=124)
check(G.eval("NS.seeds['s00002']") is None and G.eval(f"NS.seeds['{new_id}'] ~= nil") == True and not G.errors(),
      "regenerated pack: removal applied, Atelier addition kept")
check(G.eval("NS.seeds['s00001'].y") == F.eval("VestigesAtelierDB.seeds[1].y") and G.eval("NS.seeds['s00001'].x") == F.eval("VestigesAtelierDB.seeds[1].x"),
      "regenerated pack: the in-game move survives regeneration")
count = G.eval("(function() local n=0 for _ in pairs(NS.seeds) do n=n+1 end return n end)()")
check(count == n_before, f"same number of vestiges (-1 removed, +1 added) ({count} vs {n_before})")
# idempotent: regenerating twice gives the same file
with contextlib.redirect_stdout(io.StringIO()):
    gen.main(tmp / "corrections.txt", tmp / "Seeds2.lua")
check((tmp / "Seeds2.lua").read_text(encoding="utf-8") == out_src, "generator output is deterministic")
(tmp / "bad.txt").write_text("deplace s09999 100 100\n", encoding="utf-8")
try:
    with contextlib.redirect_stdout(io.StringIO()):
        gen.main(tmp / "bad.txt", tmp / "Seeds3.lua")
    refused = False
except SystemExit:
    refused = True
check(refused, "generator refuses a correction for an unknown id")
check(not F.errors(), "no runtime error in the Atelier")

# approach shift: dangerous seeds move 35 yd towards the nearest hub, in-game moves win
x0, y0 = 30.8, 64.7
nx, ny, hub = gen.approach("Elwynn Forest", x0, y0)
w, h = gen.ZONE_YARDS["Elwynn Forest"]
moved_yd = ((nx - x0) * w / 100) ** 2 + ((ny - y0) * h / 100) ** 2
road = [r for r in gen._roads("Elwynn Forest") if {r[0][0], r[1][0]} == {"Goldshire", "Westbrook Garrison"}][0]
def to_road(X, Y):
    cx, cy = gen._closest_on_segment(X * w / 100, Y * h / 100, *road)
    return ((X * w / 100 - cx) ** 2 + (Y * h / 100 - cy) ** 2) ** 0.5
check(abs(moved_yd ** 0.5 - 35) < 0.01 and to_road(nx, ny) < to_road(x0, y0) and "road Goldshire" in hub,
      f"Morgaine: shifted 35 yd towards the probable Goldshire road ({hub})")
ex, ey, why = gen.approach("Elwynn Forest", 99.0, 50.0)
check(ex < 99.0 and "away from edge" in why, f"a point against the map edge is pushed away from it ({why})")
src_now = (ROOT / "Seeds.lua").read_text(encoding="utf-8")
_mv, _rm, _, _ = gen.load_corrections()
_auto = sum(1 for d in gen.DATA if d[5] in ("rare", "elite") and d[0] not in _mv and d[0] not in _rm)
check(src_now.count("| approach ") == _auto,
      f"every rare and elite seed is shifted, unless corrected in game ({_auto} automatic)")
check("| approach " not in out_src.split('"s00001"')[1].split("\n")[0], "an in-game move replaces the automatic shift")
# a stale Atelier copy (made with an older pack) never hides the new pack
ST = Client("Stale", atelier=True, seed=180)
ST.run("""
VestigesAtelierDB.seeds[1].x = 1; VestigesAtelierDB.seeds[1].y = 1
table.insert(VestigesAtelierDB.seeds, { id = "s09000", map = 1429, x = 5000, y = 5000, t1 = 9, w1 = 70, c = 0, t2 = 0, w2 = 0 })
VestigesAtelierDB.moved = {}; VestigesAtelierDB.added = {}
SIM.Fire("ADDON_LOADED", "Vestiges_Atelier")
""")
check(ST.eval("VestigesAtelierDB.seeds[1].x") == ST.eval("NS.seeds['s00001'].x") and ST.eval("NS.seeds['s00001'].x") != 1,
      "Atelier rebuilds from the shipped pack: an old copy does not override new positions")
check(ST.eval("VestigesAtelierDB.added['s09000']") == True and ST.eval("NS.seeds['s09000'] ~= nil") == True,
      "...but keeps the founder's own vestiges, even from an older Atelier without marks")
ST.run("SIM.pos.x = 700; SIM.pos.y = -8000; SIM.prints = {}; SlashCmdList.VESTIGESATELIER('go s00002')")
check(ST.eval("VestigesAtelierDB.tour") == 2, "commands accept a stable id (go s00002)")
ST.run("SIM.prints = {}; SlashCmdList.VESTIGESATELIER('move s99999')")
check("Aucun vestige s99999" in "\n".join(ST.lua.globals().SIM.prints.values()) and not ST.errors(), "unknown id: clear message")
# a forged author cannot smuggle WoW escape codes (icons, colors, links)
XS = Client("Xss", seed=190)
for evil in ["|TInterface\\Icons\\X:500|t-Realm", "|cffff0000Fake|r-Realm", "|Hitem:1|h[x]|h-Realm", "Bad\tName-Realm"]:
    payload = f"R:abc123def:{evil}:1429:5000:5000:0:0:0:1:1:0:0:0:1795000000"
    check(XS.eval(f"NS.Decode([==[{payload}]==]) == nil") == True, f"forged author with escape codes rejected ({evil[:12]}...)")
check(XS.eval("NS.Decode([==[R:abc123def:Lyra-Realm:1429:5000:5000:0:0:0:1:1:0:0:0:1795000000]==]) ~= nil") == True, "a normal Name-Realm still passes")
# anti-tracking: own deaths and vestiges leave later, never live, not even via sync
P1 = Client("Rogue", seed=200, keep_delays=True); P2 = Client("Hunter", seed=201, keep_delays=True)
network_step([P1, P2], seconds=2, rounds=10)
P1.move(700, -8800); P1.run('SIM.Fire("PLAYER_DEAD")')
death_id = P1.eval("(function() for id in pairs(NS.db.deaths) do return id end end)()")
P1.run("NS.Engrave(4, 47, 0, 0, 0)")
leaked = []
for _ in range(10):                      # 5 minutes of play, with sync requests from the neighbour
    P2.run("NS.RequestSync(true)")
    network_step([P1, P2], seconds=3, rounds=10)
    leaked.append(P2.eval(f'NS.db.deaths["{death_id}"] ~= nil'))
    P1.advance(25); P2.advance(25)
check(not any(leaked), "a death never reaches anyone in the first minutes, even when a neighbour asks for a sync")
msg_got = P2.eval("(function() for _, e in pairs(NS.db.msgs) do if e.author == 'Rogue-Ysondre' then return true end end return false end)()")
check(msg_got == True, "the new vestige arrives after its 2-4 min delay")
P1.advance(700); P2.advance(700); network_step([P1, P2], seconds=6, rounds=5)
check(P2.eval(f'NS.db.deaths["{death_id}"] ~= nil') == True, "the death arrives after 10-15 min, when the player is long gone")
check(P1.eval("#NS.db.outbox") == 0 and not P1.errors() and not P2.errors(), "outbox emptied, no runtime error")
# a logout does not lose the queue: it is saved with the rest of the data
P3 = Client("Mage", seed=202, keep_delays=True)
P3.move(700, -8800); P3.run('SIM.Fire("PLAYER_DEAD")')
check(P3.eval("#VestigesDB.outbox") == 1, "the pending death is saved (survives a logout)")
# sync converges: 30 vestiges + 10 deaths vs 3, everything arrives, then silence
BIG = Client("Big", seed=210); SMALL = Client("Small", seed=211)
network_step([BIG, SMALL], seconds=2, rounds=10)
BIG.run("""
local now = NS.Now()
for i = 1, 40 do
    local e = { id = ("zz%06d"):format(i), author = "Auth" .. i .. "-Ysondre", map = 1429,
        x = 3000 + i * 40, y = 6000 + i * 20, inst = 0, wx = 600 + i, wy = -8800 + i, ts = now - i * 60 }
    if i <= 30 then
        e.t1, e.w1, e.c, e.t2, e.w2 = 1, (i % 90) + 1, 0, 0, 0
        NS.AddMessage(e)
    else
        e.lvl, e.class = 10, "MAGE"
        NS.AddDeath(e)
    end
end
""")
for i in (1, 2, 3):
    eid = f"zz{i:06d}"
    payload = BIG.eval(f'NS.EncodeMessage(NS.db.msgs["{eid}"], true)')
    SMALL.deliver(payload, BIG.full)
def counts(c):
    return c.eval("(function() local m, d = 0, 0 for id in pairs(NS.db.msgs) do if id:sub(1,2) == 'zz' then m = m + 1 end end for id in pairs(NS.db.deaths) do if id:sub(1,2) == 'zz' then d = d + 1 end end return m * 100 + d end)()")
check(counts(SMALL) == 300, "setup: Small knows 3 vestiges, Big 30 + 10 deaths")
SMALL.run("NS.RequestSync(true)")
traffic = 0
for _ in range(15):                       # 5 minutes of play, messages delivered as they go
    traffic += network_step([BIG, SMALL], seconds=2, rounds=10) or 0
got = counts(SMALL)
check(got == 3010, f"Small ends up with all 30 vestiges AND all 10 deaths ({got // 100} + {got % 100})")
check(SMALL.eval("NS.BucketDigest(1429)") == BIG.eval("NS.BucketDigest(1429)"), "both digests match at the end")
SMALL.run("SIM.TakeOutbox()"); BIG.run("SIM.TakeOutbox()")
SMALL.run("NS.RequestSync(true)"); network_step([BIG, SMALL], seconds=2, rounds=10)
quiet = len(BIG.outbox())
check(quiet == 0, f"once in sync, a new request gets no answer ({quiet} messages)")
# rotation: two successive answers never repeat the same slice
lst1 = [e.id for e in BIG.lua.eval("NS.PickForResponse(1429, nil)").values()][:14]
check(any(i[:2] == "zz" for i in lst1), "sanity: candidates exist")
OLD = Client("Oldie", seed=212)
check(OLD.eval("select(1, NS.Decode('Q:1429:0:0')) == 'query'") == True, "older Q requests are still understood")
check(traffic < 120, f"and it stays cheap ({traffic} messages for 37 missing entries)")
check(not BIG.errors() and not SMALL.errors(), "no runtime error during the long sync")
# discovered counter: a lifetime memory, never your own vestiges, never going down
DC = Client("Counter", seed=220)
check(DC.eval("NS.DiscoveredCount()") == 0, "a new player starts at 0")
DC.run("NS.Engrave(4, 47, 0, 0, 0)")
own = DC.eval("(function() for id, e in pairs(NS.db.msgs) do if e.author == NS.Me() then return id end end end)()")
check(DC.eval(f'NS.MarkDiscovered(NS.db.msgs["{own}"])') == False and DC.eval("NS.DiscoveredCount()") == 0,
      "your own vestige is never counted")
DC.run('NS.MarkDiscovered(NS.seeds["s00001"])')
check(DC.eval("NS.DiscoveredCount()") == 1, "a real discovery counts")
DC.run('NS.MarkDiscovered(NS.seeds["s00001"])')
check(DC.eval("NS.DiscoveredCount()") == 1, "the same vestige never counts twice")
DC.run('NS.db.discovered["s00001"] = nil; NS.Prune()')
check(DC.eval("NS.DiscoveredCount()") == 1, "the count survives when the vestige expires (lifetime memory)")
# migration of an old save: own ids and leftovers are not counted, real ones are
OLD = Client("OldSave", seed=221)
OLD.run("""
VestigesDB.version = 1
VestigesDB.discoveredTotal = nil
VestigesDB.discovered = { s00001 = 1, s00002 = 1, gone000000 = 1 }
SIM.Fire("ADDON_LOADED", "Vestiges")
""")
check(OLD.eval("VestigesDB.discoveredTotal") == 2, "an old save migrates to its 2 valid discoveries, not 3")
OLD.run("SlashCmdList.VESTIGES('purge')")
check(OLD.eval("NS.DiscoveredCount()") == 0 and not OLD.errors(), "/vg purge resets the count")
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
ANCHORS = {10: ["seltener Gegner", "enemigo raro", "inimigo raro", "редкий враг", "희귀 적", "稀有敵人"],
           31: ["Schatz", "tesoro", "tesouro", "сокровище", "보물", "寶藏"],
           55: ["Vorsicht", "prudencia", "cautela", "осторожность", "신중함", "謹慎"],
           61: ["tödlicher Sturz", "caída mortal", "queda mortal", "смертельное падение", "치명적인 낙하", "致命墜落"],
           75: ["versteckter Durchgang", "pasaje oculto", "passagem secreta", "тайный проход", "숨겨진 통로", "隱密通道"],
           93: ["Buch", "libro", "livro", "книга", "책", "書"],
           94: ["Trogg", "trogg", "trogg", "трогг", "트로그", "穴居人"],
           101: ["Harpyie", "arpía", "harpia", "гарпия", "하피", "鷹身人"],
           112: ["Dämon", "demonio", "demônio", "демон", "악마", "惡魔"],
           152: ["Reittier", "montura", "montaria", "ездовое животное", "탈것", "坐騎"],
           205: ["Stufe zu hoch", "nivel demasiado alto", "nível alto demais", "слишком высокий уровень", "너무 높은 레벨", "等級太高"]}
TR = REF.lua.eval("NS.Translations")
misaligned = [(i, c) for i, names in ANCHORS.items() for c, name in zip(["de", "es", "pt", "ru", "ko", "zhTW"], names)
              if TR[c].words[i] != name]
check(not misaligned, f"every language aligned with the phrase book on 6 anchor words {misaligned or ''}")
DEk = Client("TdeK", locale="deDE", seed=161)
check(DEk.eval("NS.RenderPhrase(1, 1, 1, 8, 80)") == "Feind voraus und dann Zeit für die Freundschaft", "German: a noun template keeps its capital after a conjunction")
DT = Client("Detect", seed=170)
DT.run('NS.Fire("COMPASS", 120, 0.7)')
check(DT.eval("VestigesCompass:IsShown()") == True and DT.eval("VestigesCompass.arrow:IsShown()") == True,
      "detector: distance and arrow both show")
DT.run("SIM.prints = {}; SlashCmdList.VESTIGES('compass')")
check("/vg detector" in "\n".join(DT.lua.globals().SIM.prints.values()), "old 'compass' word is gone: help lists /vg detector")
IT = Client("Tit", locale="itIT", seed=160)
check(IT.eval("NS.RenderPhrase(1, 1, 0, 0, 0)") == "Enemy ahead", "itIT (no Forever client): falls back to English")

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
check("ajout s00090 " in corr and "deplace s00001 3164 6437" in corr and not R.errors(), "real additions and moves are kept")
buf = io.StringIO()
(tmp / "old.txt").write_text("deplace s00001 3164 6437\najout s00014 1426 2200 5300 6 78 0 0 0\n", encoding="utf-8")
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
    return f"N:{mid}:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:{w1}:{c}:{t2}:{w2}:1"
FW.deliver(fmsg("fw0001aa", 120), "Neo-Ysondre")
FW.deliver(fmsg("fw0002aa", 1, 120, 2, 3), "Neo-Ysondre")
FW.deliver(fmsg("fw0003aa", 97), "Neo-Ysondre")
FW.deliver(fmsg("fw0004aa", 300), "Neo-Ysondre")
check(FW.eval('NS.db.msgs["fw0001aa"] ~= nil') and FW.eval('NS.db.msgs["fw0002aa"] ~= nil'), "vestiges with a future creature word are kept, not dropped")
check(FW.eval('NS.db.msgs["fw0003aa"] == nil') and FW.eval('NS.db.msgs["fw0004aa"] == nil') and not FW.errors(),
      "gap (95-100) and out-of-range words are refused, without error")
check(FW.eval("#NS.WordOrder") == 127 and FW.eval("NS.WordOrder[95]") == 101, "the composer lists the 127 known words only, new ones after the old")
check(FW.eval('NS.Words[94].text') == "trogg" and FW.eval('NS.Words[94].cat') == 1, "'trogg' is a creature")
for loc in ("deDE", "esES", "ptBR", "ruRU", "koKR", "zhTW"):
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
TX.deliver("N:fly00001:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:3:0:0:0:1", "Neo-Ysondre")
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

print("25. Never show this vestige again (local), and undo")
HV = Client("Hider", seed=210)
HV.deliver("N:hid00001:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:3:0:0:0:1", "Neo-Ysondre")
HV.deliver("N:hid00002:Neo-Ysondre:1429:5100:5000:0:1300:-8900:1:4:0:0:0:1", "Neo-Ysondre")
HV.move(902, -8900); HV.clear_events(); HV.advance(1)
check(len(HV.events("READ")) == 1, "first visit opens the popup")
HV.run('_G.VestigesReader.hideBtn:GetScript("OnClick")()')
check(HV.eval('NS.db.hidden["hid00001"] ~= nil') and HV.eval("NS.ReaderHiddenNow()")
      and HV.eval("_G.VestigesReader.hideText:GetText()") == "Vestige masqué · Annuler",
      "the link hides it and turns into 'click to undo', in place")
HV.clear_events(); HV.advance(1)
check(len(HV.outbox()) == 0, "hiding sends nothing on the network")
HV.move(960, -8900); HV.advance(1); HV.move(902, -8900); HV.clear_events(); HV.advance(1)
check(len(HV.events("READ")) == 0, "a hidden vestige no longer opens on the spot")
check(HV.eval('NS.ShownOnMap(NS.db.msgs["hid00001"], true)'), "...but stays on the world map")
HV.run('_G.VestigesReader.entry = NS.db.msgs["hid00001"]; _G.VestigesReader:SetHiddenState(true)')
HV.run('_G.VestigesReader.hideBtn:GetScript("OnClick")()')
check(HV.eval('NS.db.hidden["hid00001"] == nil') and not HV.eval("NS.ReaderHiddenNow()")
      and HV.eval("_G.VestigesReader.hideText:GetText()") == "Ne plus afficher ce vestige", "clicking it again undoes at once")
HV.run('NS.HideVestige("hid00001")'); HV.advance(1); HV.run('NS.HideVestige("hid00002")')
HV.run("SIM.prints = {}"); HV.run('SlashCmdList.VESTIGES("hidden")')
txt = "\n".join(HV.lua.globals().SIM.prints.values())
check("2 vestige(s)" in txt, "/vg hidden lists them")
HV.run('SlashCmdList.VESTIGES("unhide")')
check(HV.eval('NS.db.hidden["hid00002"] == nil') and HV.eval('NS.db.hidden["hid00001"] ~= nil'), "/vg unhide shows the last hidden again")
HV.run('NS.HideVestige("hid00002")'); HV.run('SlashCmdList.VESTIGES("unhide all")')
check(HV.eval("next(NS.db.hidden) == nil"), "/vg unhide all shows them all again")
HV.run('NS.HideVestige("hid00001"); NS.db.discovered["hid00001"] = 1')
pin = 'local p = setmetatable({entry = NS.db.msgs["hid00001"]}, {__index = VestigesMapPinMixin}); p:OnMouseUp("RightButton")'
HV.run(pin)
check(HV.eval('NS.db.hidden["hid00001"] == nil'), "right-click on the greyed pin shows it again")
# Keeper vestiges: Disparage hides them, the same way (and older saves are migrated)
OLDSAVE = 'VestigesDB = { seedVotes = { s00001 = -1 } }'
KV = Client("Keeper", seed=211, pre_lua=OLDSAVE)
check(KV.eval('NS.db.hidden["s00001"] ~= nil') and KV.eval('NS.IsVisible(NS.seeds["s00001"])'),
      "a Keeper vestige disparaged before 1.7 is now hidden, and can be shown again")
KV.run('SlashCmdList.VESTIGES("unhide")')
check(KV.eval('NS.db.hidden["s00001"] == nil'), "...with /vg unhide")
check(KV.eval("NS.db.version") == 2, "the old save is now at version 2")
KV.run('SIM.Fire("ADDON_LOADED", "Vestiges")')
check(KV.eval('NS.db.hidden["s00001"] == nil'), "...and it stays shown after a reload (the migration runs once)")
NEWER = Client("Newer", seed=212, pre_lua='VestigesDB = { version = 99, seedVotes = { s00001 = -1 } }')
check(NEWER.eval("NS.db.version") == 99 and NEWER.eval('NS.db.hidden["s00001"] == nil'),
      "a save from a newer version is left as it is")
check(not HV.errors() and not KV.errors() and not NEWER.errors(), "no Lua error")

print("26. Erasing your own vestige (/vg delete)")
# not sent yet: it never leaves
EA = Client("Eraser", seed=220, keep_delays=True)
EA.move(700, -8800); EA.run("NS.Engrave(4, 47, 0, 0, 0)")
mid = EA.eval("NS.MyVestiges()[1].id")
check(EA.eval(f'NS.EraseOwn("{mid}")') == "local", "erased while still pending")
EA.advance(400)
check(EA.eval("#VestigesDB.outbox") == 0 and not [m for m in EA.outbox() if m.startswith(("N:", "X:"))],
      "a pending vestige erased never leaves, and no erase is sent")
# already sent: X from the author, tombstones everywhere
AU = Client("Author", seed=221); B1 = Client("Bob", seed=222); C1 = Client("Cid", seed=223); OLD = Client("Late", seed=224)
for c in (AU, B1, C1, OLD): c.advance(15); c.outbox()
AU.move(700, -8800); AU.run("NS.Engrave(4, 47, 0, 0, 0)"); AU.advance(1)
sent = [m for m in AU.outbox() if m.startswith("N:")]
vid = AU.eval("NS.MyVestiges()[1].id")
for m in sent: B1.deliver(m, AU.full); C1.deliver(m, AU.full)
check(B1.eval(f'NS.db.msgs["{vid}"] ~= nil'), "Bob received the vestige")
B1.deliver(f"X:{vid}", "Mallory-Ysondre")
check(B1.eval(f'NS.db.msgs["{vid}"] ~= nil') and not B1.eval(f'NS.IsErased("{vid}")'), "an erase from anyone but the author is ignored")
AU.run(f'NS.ConfirmErase(NS.db.msgs["{vid}"])')   # no dialog in the tests: erases at once
AU.advance(1)
xs = [m for m in AU.outbox() if m.startswith("X:")]
check(xs == [f"X:{vid}"] and AU.eval(f'NS.db.msgs["{vid}"] == nil'), "/vg delete sends one X and removes it locally")
B1.deliver(xs[0], AU.full)
check(B1.eval(f'NS.db.msgs["{vid}"] == nil') and B1.eval(f'NS.IsErased("{vid}")'), "Bob loses it and keeps a tombstone")
relay = C1.eval(f'NS.EncodeMessage(NS.db.msgs["{vid}"], true)')
B1.deliver(relay, C1.full)
check(B1.eval(f'NS.db.msgs["{vid}"] == nil'), "a late relay from Cid is refused")
OLD.deliver(xs[0], AU.full); OLD.deliver(relay, C1.full)
check(OLD.eval(f'NS.db.msgs["{vid}"] == nil'), "an erase that arrives before the vestige still wins")
AU.advance(70); AU.outbox()
AU.deliver(relay, C1.full); AU.advance(1)
check([m for m in AU.outbox() if m == f"X:{vid}"] and AU.eval(f'NS.db.msgs["{vid}"] == nil'),
      "the author, seeing it relayed again, sends the erase again (and refuses it)")
check(AU.eval('next(NS.MyVestiges()) == nil'), "/vg mine no longer lists it")
B1.run("SIM.now = (SIM.now or 0)"); B1.run(f'NS.db.erased["{vid}"].t = NS.Now() - 1; NS.Prune()')
check(B1.eval(f'NS.db.erased["{vid}"] == nil'), "tombstones expire after the longest lifetime")
CM = Client("Cmd", seed=225)
CM.move(700, -8800); CM.run("NS.Engrave(4, 47, 0, 0, 0)"); CM.move(800, -8800); CM.run("NS.Engrave(1, 3, 0, 0, 0)")
CM.run("SIM.prints = {}"); CM.run('SlashCmdList.VESTIGES("mine")')
txt = "\n".join(CM.lua.globals().SIM.prints.values())
check("1. " in txt and "2. " in txt and "/vg delete N" in txt, "/vg mine lists your vestiges, newest first, with how to erase")
CM.move(760, -8800); CM.run('SlashCmdList.VESTIGES("delete")')
check(len(CM.eval("NS.MyVestiges()")) == 2, "/vg delete alone does nothing when none of yours is within 30 yd")
CM.move(795, -8800); CM.run('SlashCmdList.VESTIGES("delete")')
left = CM.eval("NS.MyVestiges()")
check(len(left) == 1 and left[1].t1 == 4, "/vg delete alone erases your nearest vestige")
CM.run('SlashCmdList.VESTIGES("delete 1")')
check(len(CM.eval("NS.MyVestiges()")) == 0, "/vg delete N erases number N of /vg mine")
check(OLD.lua.eval('NS.Decode("X:abcdef12")') is not None and OLD.lua.eval('NS.Decode("X:ab")') is None, "X is checked like any other message")
check(not any(c.errors() for c in (EA, AU, B1, C1, OLD, CM)), "no Lua error")

print("27. Logging off before your vestige leaves")
LO = Client("Leaver", seed=230, keep_delays=True)
LO.move(700, -8800); LO.run("NS.Engrave(4, 47, 0, 0, 0)")
lid = LO.eval("NS.MyVestiges()[1].id")
saved = LO.eval("#VestigesDB.outbox")
# logged off for an hour: the delay is long over, but nothing has left yet
LO.run(f'NS.db.msgs["{lid}"].hold = NS.Now() - 3600; NS.db.outbox[1].at = NS.Now() - 3600')
check(saved == 1 and LO.eval(f'NS.OnHold(NS.db.msgs["{lid}"])'), "still counted as not sent after its delay ran out offline")
check(LO.eval(f'NS.BucketDigest and select(1, NS.MapDigest(1429))') == 0, "and kept out of syncs until it really leaves")
check(LO.eval(f'NS.EraseOwn("{lid}")') == "local", "erasing it then is local: nothing is sent")
LO.advance(10)
check(not [m for m in LO.outbox() if m.startswith(("N:", "X:"))], "neither the vestige nor an erase leaves")
LO2 = Client("Back", seed=231, keep_delays=True)
LO2.move(700, -8800); LO2.run("NS.Engrave(4, 47, 0, 0, 0)")
LO2.run('for _, e in pairs(NS.db.msgs) do e.hold = NS.Now() - 3600 end; NS.db.outbox[1].at = NS.Now() - 3600')
LO2.advance(20)
check([m for m in LO2.outbox() if m.startswith("N:")] and LO2.eval("#VestigesDB.outbox") == 0,
      "back in game, it leaves within seconds")
check(not LO.errors() and not LO2.errors(), "no Lua error")

print("27b. Real vestige: the chosen vote button keeps its glow")
RV = Client("Voter", seed=241)
RV.deliver("N:vote0001:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:3:0:0:0:1", "Neo-Ysondre")
RV.move(902, -8900); RV.advance(1)
RV.run('_G.VestigesReader.up:GetScript("OnClick")()')
check(RV.eval("_G.VestigesReader.up:IsLit()") and RV.eval("_G.VestigesReader.down:IsEnabled()") and RV.eval('NS.MyVote("vote0001")') == 1,
      "Appraise: vote saved, its glow stays lit, Disparage still clickable")
RV.run('_G.VestigesReader.down:GetScript("OnClick")()')
check(RV.eval("_G.VestigesReader.down:IsLit()") and not RV.eval("_G.VestigesReader.up:IsLit()") and RV.eval('NS.MyVote("vote0001")') == -1,
      "changing your mind moves the glow")
check(not RV.errors(), "no Lua error")

print("28. /vg demo: a made-up vestige whose buttons change nothing")
DM = Client("Demo", seed=240)
DM.run('SlashCmdList.VESTIGES("demo")')
check(DM.eval("_G.VestigesReader.entry.demo") == True and DM.eval("_G.VestigesReader:IsShown()"), "/vg demo opens the popup")
DM.run('_G.VestigesReader.hideBtn:GetScript("OnClick")()')
check(DM.eval("NS.ReaderHiddenNow()") and DM.eval("next(NS.db.hidden) == nil"), "Don't show again turns into 'click to undo', saves nothing")
DM.run('_G.VestigesReader.hideBtn:GetScript("OnClick")()')
check(not DM.eval("NS.ReaderHiddenNow()"), "clicking again brings the link back")
DM.run('_G.VestigesReader.up:GetScript("OnClick")()')
R_ = "_G.VestigesReader"
check(DM.eval(f"{R_}.up:IsLit()") and not DM.eval(f"{R_}.down:IsLit()") and DM.eval(f"{R_}.up:IsEnabled()") and DM.eval(f"{R_}.down:IsEnabled()"),
      "demo Appraise: its glow stays lit, both buttons stay red and clickable")
DM.run('_G.VestigesReader.down:GetScript("OnClick")()')
check(not DM.eval(f"{R_}.up:IsLit()") and DM.eval(f"{R_}.down:IsLit()"), "demo Disparage moves the glow")
DM.run('SlashCmdList.VESTIGES("demo")')
check(not DM.eval(f"{R_}.up:IsLit()") and not DM.eval(f"{R_}.down:IsLit()"), "a new demo starts with no vote")
DM.run('SlashCmdList.VESTIGES("demo keeper")')
check(DM.eval("_G.VestigesReader.entry.seed") == True, "/vg demo keeper shows a Keeper vestige")
DM.run('_G.VestigesReader.down:GetScript("OnClick")(); _G.VestigesReader.up:GetScript("OnClick")()')
check(DM.eval("next(NS.db.seedVotes) == nil") and DM.eval("next(NS.db.votes) == nil") and not DM.errors(), "demo votes change nothing, no error")

print("29. Votes: the latest wins, early votes wait, each voter repeats his own")
V1 = Client("Vera", seed=250)
now = V1.eval("NS.Now()")
def vmsg(vid, ts): return f"N:{vid}:Neo-Ysondre:1429:5000:5000:0:900:-8900:1:3:0:0:0:{ts}"
score = lambda c, vid: c.eval(f'NS.db.msgs["{vid}"] and NS.db.msgs["{vid}"].score')
V1.deliver(vmsg("vtst0001", now), "Neo-Ysondre")
V1.deliver(f"W:vtst0001:1:{now - 100}", "Ann-Ysondre")
check(score(V1, "vtst0001") == 1, "a repeated vote (W) counts like a live one")
V1.deliver(f"W:vtst0001:1:{now - 100}", "Ann-Ysondre"); V1.deliver("V:vtst0001:1", "Ann-Ysondre")
check(score(V1, "vtst0001") == 1, "the same vote heard again changes nothing")
V1.deliver("V:vtst0001:-1", "Bea-Ysondre")
V1.deliver(f"W:vtst0001:1:{now - 500}", "Bea-Ysondre")
check(score(V1, "vtst0001") == 0, "an older vote arriving late does not undo a newer one")
V1.advance(10)
V1.deliver(f"W:vtst0001:1:{now + 10}", "Bea-Ysondre")
check(score(V1, "vtst0001") == 2, "a newer one does: changing your mind still works")
check(V1.lua.eval(f'NS.Decode("W:vtst0001:1:{now + 5000}")') is None and V1.lua.eval('NS.Decode("W:vtst0001:2:5")') is None
      and V1.lua.eval('NS.Decode("W:vtst0001:1")') is None and V1.lua.eval('NS.Decode("W:vtst0001:1:0")') is None,
      "W is checked like any other message (time from the future, bad vote, missing field)")
# a vote that arrives before its vestige waits for it
V2 = Client("Walt", seed=251)
V2.deliver(f"W:vtst0002:1:{now - 50}", "Ann-Ysondre"); V2.deliver("V:vtst0002:1", "Cid-Ysondre")
check(V2.eval('NS.db.msgs["vtst0002"] == nil') and V2.eval("NS.PendingVoteCount()") == 2, "votes on an unknown vestige are kept aside")
V2.deliver(vmsg("vtst0002", now), "Neo-Ysondre")
check(score(V2, "vtst0002") == 2 and V2.eval("NS.PendingVoteCount()") == 0, "they count as soon as the vestige arrives")
V2.deliver("V:s00001:1", "Ann-Ysondre")
check(V2.eval("NS.PendingVoteCount()") == 0, "a vote on a Keeper vestige id is never kept (they stay local)")
V2.run('NS.db.erased["vtst0003"] = { a = "Neo-Ysondre", t = NS.Now() + 100 }')
V2.deliver("V:vtst0003:1", "Ann-Ysondre")
check(V2.eval("NS.PendingVoteCount()") == 0, "nor on an erased vestige")
for i in range(45): V2.deliver(f"V:spam{i:04d}:1", "Spam-Ysondre")
check(V2.eval("NS.PendingVoteCount()") == 40, "one voter cannot keep more than 40 votes waiting")
for i in range(30):
    for who in range(14): V2.deliver(f"V:fill{i:04d}:1", f"P{who}-Ysondre")
check(V2.eval("NS.PendingVoteCount()") == 400, "and all of them together stay under 400 (oldest dropped)")
check(V2.eval("next(VestigesDB.pendingVotes) ~= nil"), "waiting votes are saved with the rest (a reload keeps them)")
V2.run("for _, l in pairs(NS.db.pendingVotes) do for _, p in pairs(l) do p.at = NS.Now() - 8 * 86400 end end; NS.Prune()")
check(V2.eval("NS.PendingVoteCount()") == 0, "they are dropped after a week without their vestige")
# each voter repeats his own votes, for the zone he is in
VR = Client("Rex", seed=252); OT = Client("Otto", seed=253)
for c in (VR, OT): c.advance(40); c.outbox()
VR.deliver(vmsg("vtst0001", now), "Neo-Ysondre"); VR.deliver(vmsg("vtst0004", now), "Neo-Ysondre")
VR.move(902, -8900); VR.run('NS.Vote("vtst0001", 1)'); VR.run('NS.Vote("vtst0004", -1)'); VR.advance(1)
live = VR.outbox()
check("V:vtst0001:1" in live and "V:vtst0004:-1" in live and not [m for m in live if m.startswith("W:")],
      "a vote still leaves once, live, as before (older clients count it)")
check(VR.eval('NS.db.voteTs["vtst0001"]["Rex-Ysondre"]') == VR.eval("NS.Now()") - 1, "your vote keeps its time")
VR.run("NS.RequestSync(true)"); VR.advance(25)
ws = sorted(m.rsplit(":", 1)[0] for m in VR.outbox() if m.startswith("W:"))
check(ws == ["W:vtst0001:1", "W:vtst0004:-1"], "arriving in a zone, you repeat your votes there, with their time")
VR.run("NS.RequestSync(true)"); VR.advance(25)
check(not [m for m in VR.outbox() if m.startswith("W:")], "not again before 20 minutes")
VR.advance(1300); VR.outbox()
OT.run("NS.RequestSync(true)"); OT.advance(1)
q = [m for m in OT.outbox() if m.startswith("S:")][0]
VR.deliver(q.replace("S:1429:", "S:1436:", 1), OT.full); VR.advance(20)
check(not [m for m in VR.outbox() if m.startswith("W:")], "someone arriving in another zone: nothing")
VR.deliver(q, OT.full); VR.advance(20)
ws = [m for m in VR.outbox() if m.startswith("W:")]
check(len(ws) == 2, "someone arriving in your zone: you repeat your votes for him")
OT.deliver(vmsg("vtst0001", now), "Neo-Ysondre")
for m in ws: OT.deliver(m, VR.full)
check(OT.eval('NS.db.votes["vtst0001"]["Rex-Ysondre"]') == 1 and score(OT, "vtst0001") == 1,
      "he gets your vote although he was not there when you cast it")
check(OT.eval('NS.db.votes["vtst0004"] == nil') and OT.eval("NS.PendingVoteCount()") == 1,
      "a vote on a vestige he lacks waits for it")
VR.run("NS.VOTE_BURST = 1; NS.VOTE_COOLDOWN = 0"); VR.run("NS.AnnounceVotes(1429)"); VR.advance(1)
ws = [m for m in VR.outbox() if m.startswith("W:")]
check(len(ws) == 1, "at most VOTE_BURST votes at a time, newest first")
VR.run('NS.Vote("vtst0004", 1)'); VR.advance(1); VR.outbox(); VR.run("NS.AnnounceVotes(1429)"); VR.advance(1)
check([m.rsplit(":", 1)[0] for m in VR.outbox() if m.startswith("W:")] == ["W:vtst0004:1"], "the vote you just changed goes first")
check(not any(c.errors() for c in (V1, V2, VR, OT)), "no Lua error")

print("30. Grammar: each word's card, in every language")
GR = {loc: Client("G" + loc, locale=loc, seed=260) for loc in ("enUS", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhTW")}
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
    ("ptBR", (11, 26), "Glória à Horda"), ("ptBR", (8, 14), "Hora do chefe"), ("ptBR", (11, 14), "Glória ao chefe"),
    ("koKR", (12, 1), "적을 찾아라"), ("koKR", (12, 14), "우두머리를 찾아라"), ("koKR", (15, 18), "여기 영웅이 잠들다"),
    ("koKR", (15, 14), "여기 우두머리가 잠들다"), ("koKR", (3, 63), "함정 주의"),
    ("ruRU", (3, 63), "Осторожно: ловушка"), ("zhTW", (6, 35), "要是有鑰匙就好了……"),
]
bad = [(loc, i, r(loc, *i), want) for loc, i, want in expect if r(loc, *i) != want]
check(not bad, f"grammar forms in every language: articles, gender, contractions, cases, particles {bad[:3] or ''}")
fallback = [("frFR", (3, 58), "Gare à : regarder en haut"), ("frFR", (15, 4), "Ici reposait : Défias"),
            ("deDE", (11, 4), "Gepriesen sei: Defias"), ("deDE", (2, 91), "Voraus keine Spur von: nichts zu sehen"),
            ("esES", (15, 62), "Aquí yacía: aguas profundas"), ("koKR", (12, 42), "찾아라: NPC")]
bad = [(loc, i, r(loc, *i)) for loc, i, want in fallback if r(loc, *i) != want]
check(not bad, f"a word with no fitting form keeps the plain template (verbs, set phrases, plural subjects, NPC) {bad or ''}")
check(r("frFR", 1, 1, 2, 3, 108) == "Ennemi en vue mais gare au troll" and r("deDE", 1, 1, 2, 2, 1) == "Feind voraus aber kein Feind voraus"
      and r("esES", 1, 1, 2, 5, 14) == "Enemigo más adelante pero ¿quizás un jefe?" and r("enUS", 9, 14, 2, 6, 35) == "Boss! but if only I had a key...",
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

for c in [A, B, C, D]:
    if c.errors():
        print("  runtime errors on", c.name, c.errors()[:3])
        failures += 1

print(f"\n{'ALL TESTS PASSED' if failures == 0 else str(failures) + ' FAILURE(S)'}")
sys.exit(1 if failures else 0)
