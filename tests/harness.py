"""The test harness for Vestiges: simulated clients, each in its own Lua 5.1
runtime, exchanging addon messages through Python. Used by every scenario."""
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
    def __init__(self, name, surname=None, locale="frFR", modern=False, seed=1, seeds_src=None, atelier=False, keep_delays=False, pre_lua=None):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        self.name, self.surname = name, surname
        self.lua.execute(STUB)
        if surname:
            self.lua.execute(f'SIM.surname = "{surname}"')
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
    def full(self):
        """The sender's name as the game gives it with a message."""
        return f"{self.name} {self.surname}" if self.surname else f"{self.name}-Ysondre"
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
        return list(self.lua.globals().SIM.errors.values())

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
