"""Relays signed with someone else's name: what a modified client can no longer do."""
from harness import Client, check

print("35. Forged relays")
BO = Client("Bob", "Noir", seed=320)
now = int(BO.eval("NS.Now()"))
def msg(op, mid, author, ts, x=5000, w1=3): return f"{op}:{mid}:{author}:1429:{x}:5000:0:900:-8900:1:{w1}:0:0:0:{ts}"
def death(op, mid, author, ts): return f"{op}:{mid}:{author}:1429:5000:5000:0:900:-8900:9:MAGE:{ts}"
known = lambda c, mid: c.eval(f'NS.db.msgs["{mid}"] ~= nil')
ALICE, EVE = "Alice Val", "Eve Mal"

BO.deliver(msg("N", "real000001", "Alice-Val", now - 60), ALICE)
for i in range(15): BO.deliver(msg("R", f"fake{i:06d}", "Alice-Val", now + i), EVE)
check(known(BO, "real000001"), "newer forged relays do not push out what the author sent")
check(BO.eval('(function() local n = 0 for _, e in pairs(NS.db.msgs) do if e.relayed then n = n + 1 end end return n end)()') == 12, "relays stay under 12 per author")
# A client that never heard the author keeps the 12 newest: both must advertise the same set.
OT = Client("Otto", "Gris", seed=321)
for i in range(3, 15): OT.deliver(msg("R", f"fake{i:06d}", "Alice-Val", now + i), EVE)
check(BO.eval("NS.BucketDigest(1429)") == OT.eval("NS.BucketDigest(1429)") and BO.eval("NS.MapDigest(1429)") == OT.eval("NS.MapDigest(1429)"),
      "the vestige kept aside is not advertised: clients still agree")
check("real000001" not in [e.id for e in BO.eval("NS.PickForResponse(1429, nil)").values()], "nor relayed")
for i in range(12): BO.deliver(msg("N", f"next{i:06d}", "Alice-Val", now + 20 + i), ALICE)
check(not known(BO, "real000001") and BO.eval("NS.Counts()")[0] == 12, "12 newer ones from the author do replace it")

# Kept aside only while the relays stand: erased by the author, or expired, they give its place back.
UM = Client("Uma", "Bleu", seed=323)
relayed = lambda: "real000003" in [e.id for e in UM.eval("NS.PickForResponse(1429, nil)").values()]
UM.deliver(msg("N", "real000003", "Alice-Val", now - 60), ALICE)
for i in range(12): UM.deliver(msg("R", f"mock{i:06d}", "Alice-Val", now + i), EVE)
aside = not relayed()
UM.deliver("X:mock000000", ALICE)
check(aside and relayed(), "a vestige kept aside is shared again once its author erases a relay")
UM.deliver(msg("R", "mock000012", "Alice-Val", now + 12), EVE)
aside = not relayed()
UM.run('NS.db.msgs["mock000001"].ts = NS.Now() - 100 * 86400; NS.Prune()')
check(aside and relayed(), "...or once a relay expires")
UM.run('NS.db.msgs["real000003"].over = true; NS.Prune()')
check(relayed(), "...and a stale mark in the saved data goes at login")

BO.deliver(msg("R", "swap000001", "Cid-Brun", now, x=1000, w1=4), EVE)
BO.deliver(msg("R", "swap000001", "Cid-Brun", now, x=2000, w1=5), "Zoe Roux")
check(BO.eval('NS.db.msgs["swap000001"].x') == 1000, "a second relay changes nothing")
BO.deliver(msg("N", "swap000001", "Eve-Mal", now, x=3000), EVE)
check(BO.eval('NS.db.msgs["swap000001"].author') == "Cid-Brun", "nor does someone else's vestige under the same identifier")
BO.deliver(msg("R", "swap000001", "Cid-Brun", now), "Cid Brun")
check(BO.eval('NS.db.msgs["swap000001"].x') == 5000 and BO.eval('NS.db.msgs["swap000001"].relayed == nil')
      and BO.eval('NS.db.msgs["swap000001"].w1') == 3, "the author's copy corrects a relayed one, even sent as a relay")
check(BO.eval("""(function() local n = 0 for _, cell in pairs(NS.grid) do for _, e in ipairs(cell) do
      if e.id == "swap000001" then n = n + 1 end end end return n end)()""") == 1, "...and it is indexed once")

DAY = 86400
bad = [msg("R", "late000001", "Cid-Brun", now - 61 * DAY), msg("R", "soon000001", "Cid-Brun", now + DAY),
       death("E", "late000002", "Cid-Brun", now - 8 * DAY), death("E", "soon000002", "Cid-Brun", now + DAY)]
check(all(BO.eval(f'NS.Decode("{m}") == nil') for m in bad), "impossible dates are refused: expired, or from the future")
check(BO.eval(f'NS.Decode("{msg("R", "good000001", "Cid-Brun", now - 59 * DAY)}")') is not None
      and BO.eval(f'NS.Decode("{death("E", "good000002", "Cid-Brun", now + 300)}")') is not None, "long-lived vestiges and clocks slightly ahead pass")

FL = Client("Flo", "Ode", seed=322)
FL.run("NS.MAX_MSGS, NS.MAX_DEATHS, NS.MAX_ERASED = 50, 40, 30")
for i in range(80):
    FL.deliver(msg("R", f"flood{i:05d}", f"Fake{i}-Mal", now), EVE)
    FL.deliver(death("E", f"grave{i:05d}", f"Fake{i}-Mal", now), EVE)
    FL.deliver(f"X:erase{i:05d}", EVE)
m, d, _ = FL.eval("NS.Counts()")
check(m == 50 and d == 50 and FL.eval("(function() local n = 0 for _ in pairs(NS.db.erased) do n = n + 1 end return n end)()") == 30,
      "a flood stops at the limits")
FL.deliver(msg("N", "real000002", "Alice-Val", now), ALICE)
FL.run("NS.Engrave(1, 3, 0, 0, 0)")
check(known(FL, "real000002") and FL.eval("#NS.MyVestiges()") == 1, "...and still leaves room for authors, and for you")
check(not any(c.errors() for c in (BO, OT, UM, FL)), "no Lua error")
