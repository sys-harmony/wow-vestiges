"""Surnames: every form of a name is one player, and saves from before 1.11.0 are repaired."""
from harness import Client, check, network_step

print("33. Surnames: the sender is recognised")
AL = Client("Alice", "Val", seed=300); BO = Client("Bob", "Noir", seed=301); NO = Client("Nora", seed=302)
for c in (AL, BO, NO): c.advance(40); c.outbox()
forms = ["Alice Val", "Alice Val-Ysondre", "Alice-Val", "Alice-Val-Ysondre"]
check(all(AL.eval(f'NS.FullName("{f}")') == "Alice-Val" for f in forms) and AL.eval("NS.Me()") == "Alice-Val",
      "every form of a full name reads the same")
check(AL.eval('NS.FullName("Élise D\'Àrc")') == "Élise-D'Àrc" and AL.eval('NS.FullName("")') is None, "accents and apostrophes are kept")
check(NO.eval("NS.Me()") == "Nora-Ysondre" and NO.eval('NS.FullName("Nora")') == "Nora-Ysondre", "without a surname, the realm as before")
AL.move(700, -8800); AL.run("NS.Engrave(4, 47, 0, 0, 0)"); AL.advance(1)
vid = AL.eval("NS.MyVestiges()[1].id")
live = [m for m in AL.outbox() if m.startswith("N:")]
check(len(live) == 1 and ":Alice-Val:" in live[0], "signed First-Surname, as in earlier versions")
BO.deliver(live[0], "Alice Autre")
check(BO.eval(f'NS.db.msgs["{vid}"] == nil'), "a namesake with another surname cannot send it")
BO.deliver(live[0], AL.full)
check(BO.eval(f'NS.db.msgs["{vid}"] ~= nil'), "received live from its author")
BO.run(f'NS.Vote("{vid}", 1)'); BO.advance(1)
votes = [m for m in BO.outbox() if m.startswith("V:")]
for m in votes: AL.deliver(m, BO.full); BO.deliver(m, BO.full)   # the channel also hands you your own messages
check(AL.eval(f'NS.db.msgs["{vid}"].score') == 1 and BO.eval(f'NS.db.msgs["{vid}"].score') == 1, "a vote counts once, for its voter too")
AL.run(f'NS.EraseOwn("{vid}")'); AL.advance(1)
for m in [m for m in AL.outbox() if m.startswith("X:")]: BO.deliver(m, AL.full)
check(BO.eval(f'NS.db.msgs["{vid}"] == nil and NS.IsErased("{vid}")'), "the author's erasure is obeyed")

print("34. Updating a save from 1.10.1")
# As 1.10.1 left it: own votes under First-Surname, everyone's (own echo included) under
# "First Surname-Realm", and an erasure its vestige never matched.
SAVE = """
local now = GetServerTime()
local function msg(id, author, relayed)
    return { id = id, author = author, kind = "msg", map = 1429, x = 5000, y = 5000, inst = 0, wx = 900, wy = -8900,
        t1 = 1, w1 = 3, c = 0, t2 = 0, w2 = 0, ts = now - 86400, score = 9, relayed = relayed }
end
VestigesDB = { version = 2, discoveredTotal = 5, discovered = { other00001 = now },
    msgs = { mine000001 = msg("mine000001", "Alice-Val"), other00001 = msg("other00001", "Bob-Noir", true),
             gone000001 = msg("gone000001", "Bob-Noir", true), kept000001 = msg("kept000001", "Cid-Brun", true) },
    deaths = { dead000001 = { id = "dead000001", author = "Alice-Val", map = 1429, x = 1, y = 1, inst = 0, wx = 0, wy = 0,
        lvl = 9, class = "MAGE", ts = now - 60, hold = now + 60 } },
    outbox = { { id = "dead000001", kind = "death", at = now + 60 } },
    votes = { other00001 = { ["Alice-Val"] = -1, ["Alice Val-Ysondre"] = 1, ["Cid Brun-Ysondre"] = 1 },
              mine000001 = { ["Bob Noir-Ysondre"] = 1, ["Nora-Ysondre"] = 1 } },
    voteTs = { other00001 = { ["Alice-Val"] = now - 10, ["Alice Val-Ysondre"] = now - 500, ["Cid Brun-Ysondre"] = now - 20 } },
    pendingVotes = { later00001 = { ["Bob Noir-Ysondre"] = { v = 1, t = now - 50, at = now - 50 } } },
    erased = { gone000001 = { a = "Bob Noir-Ysondre", t = now + 86400 }, kept000001 = { a = "Bob Noir-Ysondre", t = now + 86400 } } }
"""
UP = Client("Alice", "Val", seed=310, pre_lua=SAVE)
check(UP.eval("NS.db.version") == 3 and not UP.errors(), "the save moves to version 3 without error")
check(UP.eval("#NS.MyVestiges()") == 1 and UP.eval('NS.db.msgs["mine000001"].author') == "Alice-Val", "your vestiges are still yours")
check(UP.eval('NS.MyVote("other00001")') == -1 and UP.eval('NS.db.msgs["other00001"].score') == 0, "your vote and its echo are one vote again: the latest")
check(UP.eval('NS.db.msgs["mine000001"].score') == 2 and UP.eval('NS.db.voteTs["mine000001"]["Bob-Noir"]') == 1, "votes from before vote times are kept")
check(UP.eval('NS.db.pendingVotes["later00001"]["Bob-Noir"].v') == 1, "waiting votes follow their voter")
check(UP.eval('NS.db.msgs["gone000001"] == nil') and UP.eval('NS.db.msgs["kept000001"] ~= nil'), "a vestige its author erased goes, others stay")
check(UP.eval("NS.DiscoveredCount()") == 5 and UP.eval('NS.db.discovered["other00001"] ~= nil'), "discoveries are untouched")
UP.deliver("V:other00001:-1", "Cid Brun")
check(UP.eval('NS.db.msgs["other00001"].score') == -2, "a voter known under the old form changes their vote, not adds one")
UP.advance(80)
check([m for m in UP.outbox() if m.startswith("D:dead000001:Alice-Val:")] and UP.eval("#NS.db.outbox") == 0, "what was waiting to leave still leaves")
UP.run('NS.db.votes["other00001"]["Alice-Val"] = 1; SIM.Fire("ADDON_LOADED", "Vestiges"); SIM.Fire("PLAYER_LOGIN")')
check(UP.eval('NS.MyVote("other00001")') == 1 and not UP.errors(), "the next login changes nothing")
# Should the game have named this character otherwise before, their own vestiges follow them.
OS = Client("Alice", "Val", seed=311, pre_lua=SAVE.replace("Alice-Val", "Alice-Ysondre")
            .replace('"Cid-Brun", true', '"Alice-Ysondre", true') + 'function UnitFullName() return "Alice", "Ysondre" end')
check(OS.eval("#NS.MyVestiges()") == 1 and OS.eval('NS.MyVote("other00001")') == -1 and OS.eval('NS.db.deaths["dead000001"].author') == "Alice-Val",
      "another old signature: your vestiges, deaths and votes take the new one")
check(OS.eval('NS.db.msgs["kept000001"].author') == "Alice-Ysondre", "...but not a relayed vestige, maybe a namesake's")
check(not any(c.errors() for c in (AL, BO, NO, UP, OS)), "no Lua error")
