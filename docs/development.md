# Developing Vestiges: the Keeper's vestiges

The Keeper's vestiges ship with the addon, so the first players never find an empty map. They are signed "Keeper of the Vestiges" and have a pale blue tint.

- They never travel over the network.
- Any player can disparage them: they then disappear for that player only.
- They step aside on their own once 3 real vestiges are engraved within 60 yd. Players take over naturally.

## The starter pack (done)

`tools/gen_seeds.py` generates `Vestiges/Seeds.lua` from cross-checked public data: 67 vestiges in 20 zones (at most 3 rares per zone). Each line of the file states its source and its confidence level:

- **V (verified)**: coordinates from the Forever client (metabot.gg) confirmed by a second source, or a place two guides put at the same spot. 19 vestiges: 7 around Stormwind, 5 dungeon entrances, the 3 verified steps of the sleeping bag and 4 winks.
- **P (probable)**: a single source, accurate to about 50 yd. Their phrases use "?" or "Likely" to stay honest.

These vestiges only have map coordinates: the addon places them itself, nobody has to go there. To fix or extend the pack, edit the `DATA` list of the generator and run `python3 tools/gen_seeds.py` again, or use the Atelier (which imports the existing pack). **Corrections made in game are never lost**: the generator reads `tools/corrections.txt` (moves, removals, additions, by identifier) on every run. It refuses a correction aimed at an unknown identifier.

**Rares and elites are moved back automatically**: the generator does not put these vestiges on the monster's spawn point. It moves them 35 yd out along the most likely way in, in a weighted direction that mixes three clues:

- **Villages and quest hubs** (the `HUBS` list, never the gates of a capital): they all pull, the closest ones much harder.
- **Likely roads**: with no road data available, the generator links each village to its nearest neighbours. The closest of these approximate roads (within 400 yd) pulls the point.
- **Map edges**, often mountains or coasts: within 250 yd, they push the point away.

Players thus read "Be wary of the rare enemy" about 45 yd from the monster, before it attacks. The comment on each line of `Seeds.lua` lists the clues used. A `/vga move` made in game always overrides this: only the cases that land badly (water, cliff, the other faction's camp) need fixing.

**Frozen identifiers**: each entry of the generator carries its identifier (`s00001`…). Never renumber or reuse an identifier (the `RETIRED` list), or the players' votes and discoveries end up on the wrong vestige. A new entry takes a new identifier.

Left out on purpose: rares with several spawn points, and places with no reliable coordinates for Forever (Hogger, Mor'Ladim).

## Setup (maintainer only)

Copy `Vestiges` **and** `Vestiges_Atelier` into `Interface/AddOns`. The Atelier is never published: `.pkgmeta` keeps it out of the package.

## The workflow

1. **Place**: go to the spot, type `/vga`, compose the phrase and engrave. The vestige appears at once, as players will see it. The Atelier warns you when another Keeper's vestige is within 40 yd.
2. **Check**: `/vga check` reports vestiges too close together, duplicates, crowded zones (more than 12) and invalid phrases.
3. **Fix**: a vestige is badly placed (a rare whose point falls inside a house, for example)? Stand at the logical spot: on the way in, out of reach of aggressive monsters. Type `/vga move N` (or `/vga move` alone for the nearest vestige): it lands **under your feet, in a single step**, with its identifier and its phrase. The discovery window opens at once, which confirms the position. A misstep? `/vga undo`. Beyond 300 yd, the Atelier refuses (probably a wrong number). The trigger radius stays 10 yd for every vestige, the Keeper's and the players' alike.
4. **Review**: `/vga next` sets a waypoint on each vestige, one after the other. Read them again on the spot, with fresh eyes. `/vga del N` deletes a vestige. `/vga undo` cancels the last action (engraving, move or deletion).
5. **Export**: `/vga export` opens a window. Press Ctrl+A then Ctrl+C, and replace the whole content of `Vestiges/Seeds.lua` with that text, untouched. Then `/vga corrections` opens a second window: paste its content into `tools/corrections.txt` (it replaces the old one).
6. **Publish**: commit `Seeds.lua` and `tools/corrections.txt`, then release a version (see below).

Identifiers (`s00001`, `s00002`…) are never reused, even after a deletion. Updating the pack therefore never breaks the votes players have already cast.

## What makes a good Keeper's vestige

A Keeper's vestige must **teach the player something**, or **make them look up**. Otherwise, better to place nothing.

| Kind of place | Example phrases |
|---|---|
| Shortcut or hard-to-see passage | "Seek a hidden passage", "Shortcut!" |
| Elite or patrol on a quest route | "Be wary of the patrol", "Elite enemy ahead but try going around" |
| Deadly fall, treacherous cliff | "Be wary of the deadly fall" |
| Remarkable view | "Beautiful view!", "Ahh, the journey..." |
| Safe spot to rest near a hard area | "Safe spot?", "Time for resting" |
| Well-hidden chest or treasure (not too close) | "Seek: try looking up", "Could this be a treasure?" |
| Where everyone dies the first time | "Here lay a fool", "If only I had patience..." |
| Nostalgic wink | "Ahh, the good old days...", "Visions of murloc..." |

### Golden rules

- **Checked on the spot, in the current version.** Forever changes the world: never place a vestige from memory.
- **20 to 30 vestiges for the starting zones**, then 5 to 8 per zone. Fewer, but better.
- **At least 40 yd between two vestiges**, and never in front of a quest giver or a mailbox, where everyone stops.
- **Vary the templates**: never the same phrase twice, and a mix of help, humour and contemplation.
- **No spoilers** of quests or major story: the point is to help players discover, not to give everything away.

## The phrase lab

`python3 tools/phrase_lab.py` renders every phrase fragment (15 templates × every word) in the 8 client languages with the addon's own code, runs the automatic checks (each language's punctuation, elision, conjunctions, repeated words…), grades each fragment (Natural, Acceptable, Awkward) and writes `tools/phrase_lab.xlsx`: summary, one sheet per language, the Keeper's vestiges in every language, checks, missing words, method. The grading rules are at the top of the script. Run it again after every change to words or templates and compare the figures. A word added without a class in the script stops the tool: give it its class.

**Adding a word**: `MORE_WORDS` in `Locales.lua` (index within its category's block), its translation in each language of `Translations.lua`, its grammar card in `Grammar.lua` (English: nothing for a countable noun, `m` for no article, `t` for always "the"; French, Spanish, Portuguese, German: gender and markers, see the header of each language), its class in `tools/phrase_lab.py`. Then run the tests and the lab again.

## Checking

```sh
luacheck .                    # lint, configured in .luacheckrc
pip install lupa              # once
python3 tests/run_tests.py    # multi-client tests of the addon's code, on Lua 5.1
python3 tools/gen_seeds.py    # must leave Vestiges/Seeds.lua unchanged
```

`tests/run_tests.py` runs the files of `tests/scenarios/` in order. Each scenario starts its own simulated clients with the tools of `tests/harness.py` (`Client`, `check`, `network_step`); a new test goes in the scenario of its theme, or in a new file added to `SCENARIOS` in `run_tests.py`.

The CI runs all three on every push, and before every release: it fails if `Seeds.lua` differs from what the generator produces, so the shipped pack always matches `DATA` and `tools/corrections.txt`. `.luacheckrc` lists the WoW API the addon and the Atelier use: luacheck reports any other global, which is either new API to add to the list or a typo.

## Saved data

`VestigesDB` carries a version number. `MIGRATIONS` in `Vestiges/Core.lua` upgrades an older save one version at a time, once; a save from a newer version of the addon is left as it is. Never edit a published migration: add a new one, and a test in `tests/run_tests.py`.

## Releasing a version

The version number comes from the git tag: the TOC holds `@project-version@`, which the BigWigs packager fills in.

1. In `Vestiges/CHANGELOG.md`, turn `## Unreleased` into the version and its date (or add the version at the top).
2. If the page changes, update `docs/description.md`: it is the source of the CurseForge and Wago page.
3. Commit and push, then tag the version and push the tag:

   ```sh
   git tag -a 1.8.4 -m "Vestiges 1.8.4"
   git push origin 1.8.4
   ```

The release workflow runs the lint and the tests on the tagged commit, then the packager publishes to CurseForge, Wago and GitHub Releases.
