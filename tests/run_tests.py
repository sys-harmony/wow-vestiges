"""Offline end-to-end tests for Vestiges: several simulated clients in
separate Lua 5.1 runtimes, exchanging addon messages through Python.
Runs the scenarios of scenarios/ in order; harness.py holds the shared tools."""
import importlib, sys
import harness

SCENARIOS = [
    "s01_network",
    "s02_keeper_seeds",
    "s03_compass_and_maps",
    "s04_atelier_and_sync",
    "s05_commands_and_languages",
    "s06_hide_erase_votes",
    "s07_grammar",
    "s08_secrets",
    "s09_names",
    "s10_forged_relays",
]
for name in SCENARIOS:
    importlib.import_module("scenarios." + name)

from scenarios.s01_network import A, B, C, D
for c in [A, B, C, D]:
    if c.errors():
        print("  runtime errors on", c.name, c.errors()[:3])
        harness.failures += 1

failures = harness.failures
print(f"\n{'ALL TESTS PASSED' if failures == 0 else str(failures) + ' FAILURE(S)'}")
sys.exit(1 if failures else 0)
