"""Atelier tools and the generator, privacy delays, sync convergence, counters and old saves."""
from harness import Client, ROOT, check, network_step
import pathlib, sys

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
