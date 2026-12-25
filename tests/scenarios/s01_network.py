"""Loading, engraving and propagation, validation, votes, discovery, gossip sync, deaths, caps, UI paths."""
from harness import Client, check, network_step
import random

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
bad = ["N:abc", "N:" + ":".join(["x"] * 14), "V:abcdef:5", "Q:1:2", "N:abcdef12:A-B:1:1:1:0:0:0:99:1:0:0:0:1780000000",
       "N:abcdef12:A-B:1:1:1:0:0:0:1:1:0:3:0:1780000000", "x" * 300, "", "R:ABCDEFGH:A-B:1:1:1:0:0:0:1:1:0:0:0:1780000000"]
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
B.run("wipe(NS.db.discovered)")   # Bob read it on arrival (they stood on it): forget, so it is treasure again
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
    U.run('VestigesMapPinMixin.Icon = CreateFrame(); VestigesMapPinMixin.Halo = CreateFrame(); VestigesMapPinMixin.SetPosition = function() end; VestigesMapPinMixin.SetSize = function() end')
    U.run('VestigesMapPinMixin:OnAcquired({kind="msg", x=4200, y=6500, t1=1,w1=1,c=0,t2=0,w2=0, author="A-B", ts=1, score=4}); VestigesMapPinMixin:OnMouseEnter()')
    U.run('VestigesMapPinMixin:OnAcquired({kind="death", x=1, y=1, class="MAGE", author="A-B", ts=1, lvl=3}); VestigesMapPinMixin:OnMouseEnter()')
    U.run('SlashCmdList.VESTIGES("stats"); SlashCmdList.VESTIGES("help"); SlashCmdList.VESTIGES("detector")')
    check(not U.errors(), f"composer/popup/pins/slash run cleanly ({'modern dropdown' if modern else 'fallback picker'})")
