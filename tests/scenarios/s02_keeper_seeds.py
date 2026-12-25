"""The Keeper's vestiges shipped with the addon, and the founder's Atelier."""
from harness import Client, check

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
forged = "N:s00002:Mal-Ysondre:1429:1:1:0:0:0:1:1:0:0:0:1780000000"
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
check("too close" in txt, "check flags seeds placed too close")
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
