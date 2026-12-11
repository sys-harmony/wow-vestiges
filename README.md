# Vestiges

*Travelers pass. Their words remain.*

**Leave short messages engraved in the world of WoW: Forever, exactly where you stand. Other adventurers find them on the spot, appraise them, and leave their own.**

- Build phrases from 15 templates, 10 conjunctions and 127 words, in the language of your client.
- A small golden arrow and its distance lead you to the nearest undiscovered vestige.
- Appraise or disparage: well-rated vestiges last longer, heavily disparaged ones fade away.
- Works with nothing to set up. Type `/vg`.

## Install

Download Vestiges from CurseForge or Wago with your addon manager, or take the zip from the [Releases](../../releases) page and copy the `Vestiges` folder into your `Interface/AddOns/` folder.

The full user guide is in [`Vestiges/README.md`](Vestiges/README.md). What changed in each version is in [`Vestiges/CHANGELOG.md`](Vestiges/CHANGELOG.md).

## Report a bug

Open an [issue](../../issues) with your Vestiges version, what you were doing, and the Lua error if there is one (`/console scriptErrors 1` shows them).

## Repository layout

| Path | Content |
|---|---|
| `Vestiges/` | The addon, exactly as players get it |
| `Vestiges_Atelier/` | The founder's workshop, a second addon for placing the Keeper's vestiges. Not published |
| `tests/` | Offline tests, run with Python and `lupa` (`python3 tests/run_tests.py`) |
| `tools/` | Generators and phrase tools |
| `docs/development.md` | How the Keeper's vestiges are made and placed, and how to add words |
| `docs/description.md` | The text of the CurseForge and Wago page, in English and French |
| `.pkgmeta` | Packaging rules for the BigWigs packager |

Releases are built and published by the [BigWigs packager](https://github.com/BigWigsMods/packager).

## License

[MIT](LICENSE) © sys-harmony
