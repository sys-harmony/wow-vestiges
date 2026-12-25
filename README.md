<p align="center">
  <img src="docs/images/banner.png" alt="Vestiges: travelers pass, their words remain" width="900">
</p>

<p align="center">
  <a href="https://github.com/sys-harmony/wow-vestiges/actions/workflows/tests.yml"><img src="https://github.com/sys-harmony/wow-vestiges/actions/workflows/tests.yml/badge.svg" alt="Tests"></a>
  <a href="https://github.com/sys-harmony/wow-vestiges/releases"><img src="https://img.shields.io/github/v/release/sys-harmony/wow-vestiges?sort=semver" alt="Latest release"></a>
  <a href="https://www.curseforge.com/wow/addons/vestiges"><img src="https://img.shields.io/curseforge/dt/1836060?label=CurseForge" alt="CurseForge downloads"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sys-harmony/wow-vestiges" alt="MIT license"></a>
</p>

**Vestiges** lets players of **World of Warcraft: Forever** engrave short messages in the world, exactly where they stand. Other players discover them on the spot, appraise or disparage them, and leave their own. There is no server: clients exchange vestiges directly over a hidden addon channel.

Get it on [CurseForge](https://www.curseforge.com/wow/addons/vestiges), [Wago](https://addons.wago.io/addons/mKOadENx) or from the [Releases](../../releases) page. The player guide is [`Vestiges/README.md`](Vestiges/README.md).

<p align="center">
  <img src="docs/images/3-languages.png" alt="One vestige travels as word numbers and is read in each client's own language" width="720">
</p>

## Highlights

- **Peer-to-peer replication.** Each client keeps its own copy of the world's vestiges and syncs it, zone by zone, with other players by gossip: a request carries 16 bucket fingerprints, so peers only send the buckets that differ. The wire format is documented at the top of [`Net.lua`](Vestiges/Net.lua).
- **Trust without a server.** New vestiges, deaths and votes are only accepted from their author, whom the game server authenticates as the sender; relays, used for gossip, cannot be authenticated, so they are capped and never replace what came from the author. Votes are last-writer-wins on the server clock, so duplicates and late or out-of-order messages converge.
- **Rate limits and privacy.** Sending goes through a token bucket that stays under the client's per-prefix limits. A vestige leaves 2 to 4 minutes after it is engraved and a death 10 to 15 minutes later, so the addon cannot be used to track players. Nothing is sent inside instances.
- **Language-neutral messages.** Only word numbers travel; each client builds the sentence with its own grammar (articles, gender, cases, particles) in the 9 languages of the client ([`Grammar.lua`](Vestiges/Grammar.lua)). No free text means nothing to moderate. [`tools/phrase_lab.py`](tools/phrase_lab.py) renders and grades every template × word in every language.
- **Generated starter content.** The Keeper's vestiges are generated from cross-checked public data ([`tools/gen_seeds.py`](tools/gen_seeds.py)). Warnings about rare enemies are moved 35 yards out along the most likely way in, weighed between villages, approximated roads and map edges. Identifiers are frozen so players' votes never land on the wrong vestige; the CI checks that the shipped [`Seeds.lua`](Vestiges/Seeds.lua) matches its generator.
- **Tested as a network.** The tests run several simulated clients, each in its own Lua 5.1 runtime, exchanging addon messages; saved data is upgraded through numbered migrations, also tested.

## Repository layout

| Path | Content |
|---|---|
| [`Vestiges/`](Vestiges) | The addon, exactly as players get it |
| [`Vestiges_Atelier/`](Vestiges_Atelier) | The maintainer's workshop: a second addon to place the Keeper's vestiges in game and export them. Never published |
| [`tests/`](tests) | Multi-client tests driven from Python through `lupa`: a WoW stub, the harness and one scenario file per theme in `tests/scenarios/` |
| [`tools/`](tools) | The Keeper's vestiges generator and its in-game corrections, the phrase lab |
| [`docs/`](docs) | [Development guide](docs/development.md) (Keeper's vestiges, the Atelier, adding words), the CurseForge and Wago page text, images |
| [`.github/workflows/`](.github/workflows) | Lint and tests on every push; release on every tag |
| `.luacheckrc`, `.pkgmeta` | Lint rules, and packaging rules for the BigWigs packager |

## Development

```sh
luacheck .                    # lint
pip install lupa              # once
python3 tests/run_tests.py    # multi-client tests on Lua 5.1
python3 tools/gen_seeds.py    # regenerate Vestiges/Seeds.lua
```

**Releases** are cut by pushing a tag. The release workflow runs the lint and the tests on the tagged commit, then the [BigWigs packager](https://github.com/BigWigsMods/packager) publishes to CurseForge, Wago and GitHub Releases. The version number comes from the tag; what changed is in [`Vestiges/CHANGELOG.md`](Vestiges/CHANGELOG.md).

## Bugs and ideas

Open an [issue](../../issues/new/choose): a bug form, and one to suggest a Keeper's vestige or a new word.

## License

[MIT](LICENSE) © sys-harmony. World of Warcraft is a trademark of Blizzard Entertainment; this project is not affiliated with or endorsed by Blizzard. The idea comes from [Tombstones](https://www.curseforge.com/wow/addons/tombstones) for WoW Classic Era, and from the messages strangers leave each other in *Demon's Souls*, *Dark Souls* and *Elden Ring*.
