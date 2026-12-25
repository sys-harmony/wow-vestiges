"""Secret values: what the game hides in combat is never used."""
from harness import Client, check
from lupa.lua51 import LuaError

print("31. Secret values in combat")
X = Client("Secret", seed=270)
Y = Client("Sender", seed=271)
Y.advance(15); Y.outbox(); Y.run("NS.Engrave(1, 3, 0, 0, 0)"); Y.advance(1)
msg = next(m for m in Y.outbox() if m.startswith("N:"))
X.run("SIM.combat = true")
X.lua.globals().MSG, X.lua.globals().FROM = msg, Y.full
X.run('SIM.Fire("CHAT_MSG_ADDON", "VESTIGES1", SIM.Secret(MSG), "CHANNEL", SIM.Secret(FROM))')
check(X.eval("(function() for _ in pairs(NS.db.msgs) do return false end return true end)()") and not X.errors(),
      "a secret addon message is left alone, without error")
X.run('SIM.Fire("CHAT_MSG_ADDON", "VESTIGES1", MSG, "CHANNEL", FROM)')
check(X.eval("(function() for _ in pairs(NS.db.msgs) do return true end return false end)()"), "the same message, readable, is kept")

# The fake client itself: a field of an event's table read in combat without
# issecretvalue fails the test, as testing it would error in the game.
X.run("""NS.On("TEST_PAYLOAD", function(info) if info.flag then SEEN = true end end)
         NS.On("TEST_PAYLOAD_CHECKED", function(info) local f = info.flag if issecretvalue(f) then return end end)""")
try:
    X.run('SIM.Fire("TEST_PAYLOAD", { flag = true })')
    caught = ""
except LuaError as e:
    caught = str(e)
check("field flag read in combat without issecretvalue" in caught, "test client: an unchecked field read in combat fails the test")
X.run('SIM.Fire("TEST_PAYLOAD_CHECKED", { flag = true })')
X.run("SIM.combat = false")
X.run('SIM.Fire("TEST_PAYLOAD", { flag = true })')
check(X.eval("SEEN") == True, "out of combat, the same table is readable")
X.run("SIM.combat = true")
check(X.eval("(pcall(function() return SIM.Secret(3) + 1 end))") is False and X.eval("(pcall(function() return SIM.Secret('a') .. 'b' end))") is False,
      "test client: adding to or joining a secret errors")
X.run("SIM.combat = false")

print("32. A Lua error is reported, and stops nothing else")
ER = Client("Oops", seed=280)
ER.run("""NS.debug = false; RAN = 0
NS.On("TEST_ERROR", function() error("broken handler") end)
NS.On("TEST_ERROR", function() RAN = RAN + 1 end)
NS.Listen("TEST_CALLBACK", function() error("broken callback") end)
NS.Listen("TEST_CALLBACK", function() RAN = RAN + 1 end)
SIM.Fire("TEST_ERROR"); NS.Fire("TEST_CALLBACK")""")
check(len(ER.errors()) == 2 and "broken handler" in ER.errors()[0] and "broken callback" in ER.errors()[1],
      "both errors reach the game's error handler, debug mode or not")
check(ER.eval("RAN") == 2, "the other handlers still ran")
