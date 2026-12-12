# Balatro LiveTracker

A mod for [Balatro](https://www.playbalatro.com/) that shows, inside the game, how far you are from
each completion milestone and exactly which items are still missing. During a run it also tells you
what winning that run would add.

- The same **progress percentage** the game shows on its Stats screen, with the four tallies behind
  it (Collection, Challenges, Joker Stickers, Deck Stake Wins).
- A button for each milestone: **Completionist**, **Completionist+**, **Completionist++** and
  **Challenges**. Each opens a list of what counts towards it.
- **Not done / Done / All** filter in every list.
- Completionist is split by item type: Jokers, Tarot, Planet and Spectral cards, Vouchers, Booster
  Packs, Editions, Decks, Blinds and Tags, each with its own count.
- Everything is shown with the game's own cards, stickers and tooltips, so hovering a card works
  exactly as it does in the Collection. Locked cards say how to unlock them.
- Like the game, locked and undiscovered items are kept secret by default. Turn on **Reveal
  undiscovered items** to see their names, art and effects.
- **Deck sticker**: during a run, the deck pile carries a sticker for the best stake you have won
  with that deck, the way jokers carry theirs.
- **Run panel**: two lines of text and a bar in the top right, just below your consumables, during
  a run. It follows the next milestone you have not finished and shows how far along that one is,
  for example `C++ 89%`, `16 jokers left` and a 134/150 bar. It moves from Completionist (`C`) to
  Completionist+ (`C+`), Completionist++ (`C++`) and finally `Challenges`, and reads `100%` when
  everything is done. It has no background and nothing to click.
- **Run details**: during a run, the tracker's first screen lists what a win would add in full.

The mod only reads your progress. It never changes your save, your unlocks or the game's rules.

> Unofficial fan mod. Not affiliated with LocalThunk or Playstack. You need your own copy of Balatro.

## Install

You need [Steamodded](https://github.com/Steamodded/smods/wiki) (which in turn needs
[Lovely](https://github.com/ethangreen-dev/lovely-injector)). If you already use Balatro mods, you
have both.

1. Download `BalatroLiveTracker-….zip` from the Releases page.
2. Unzip it into Balatro's `Mods` folder, so that you end up with `Mods/BalatroLiveTracker/`:
   - Windows: `%AppData%\Balatro\Mods`
   - macOS: `~/Library/Application Support/Balatro/Mods`
   - Linux (Steam Proton): `<Steam library>/steamapps/compatdata/2379780/pfx/drive_c/users/steamuser/AppData/Roaming/Balatro/Mods`
3. Start the game. **LiveTracker** appears in the Mods list.

To work from a checkout instead, clone this repository straight into the `Mods` folder.

## Use

| To | Do this |
|---|---|
| Open or close the tracker | Press **F4**, or choose **Options > LiveTracker** |
| Open it during a run | Pause and choose **Options > LiveTracker**, or press **F4** |
| Reveal undiscovered items | Tick **Reveal undiscovered items** on the tracker's first screen |
| Hide the run panel | **Mods > LiveTracker > Config**, untick **Show the panel during a run** |
| Hide the deck sticker | **Mods > LiveTracker > Config**, untick **Show best stake on the deck pile** |

The run panel reads like this:

| Line | Meaning |
|---|---|
| `C++ 89%` | The milestone being followed, and how far along it is. The percentage is for that milestone only; the game's overall figure is on the tracker's first screen. |
| `16 jokers left` | 16 jokers still need a Gold Stake win. For `C` it counts items to discover, for `C+` decks, for `Challenges` challenges. |
| The bar | The same as a count, for example 134/150. |

To make the panel larger or smaller, set `hud_scale` in the mod's saved settings
(`config/BalatroLiveTracker.jkr` in Balatro's save folder): `1` is normal, `0.7` smaller, `1.3`
larger.

Wins in challenge runs and seeded runs do not count towards deck stakes or joker stickers. This
follows the game.

## How completion is counted

These are the game's own rules (`set_profile_progress` and `set_discover_tallies` in the game's
code), and the mod reads stake wins through the game's own functions, so its numbers always match
the Stats screen.

| Tally | Counts |
|---|---|
| Collection | items discovered, out of 340 |
| Deck Stake Wins | for each of the 15 decks, the highest stake won (1 to 8), out of 120 |
| Joker Stickers | for each of the 150 jokers, the highest stake won while holding it, out of 1200 |
| Challenges | challenges completed, out of 20 |

The overall percentage is the average of those four, rounded down the way the game does it.

| Milestone | Done when |
|---|---|
| Completionist | everything in the collection is discovered |
| Completionist+ | every deck has a Gold Stake win |
| Completionist++ | every joker has a Gold Stake win |
| Challenges | every challenge is completed |

All four together are 100% on the Stats screen.

## Limits

- **Other mods**: jokers, decks, stakes, challenges and other items added by mods are counted, as
  the game itself counts them, so the totals above grow. With mods that add stakes which branch
  instead of forming one ladder, the "a win adds" figures on the tracker's first screen are an
  estimate.
- **Languages**: card, deck, stake and challenge names follow the game's language. The mod's own
  labels are in English.
- **Controller**: not tested. The tracker is reachable from the Options menu.

## Building from source

There is nothing to compile: the mod is plain Lua loaded by Steamodded.

```sh
luajit tests/progress_test.lua   # or: lua tests/progress_test.lua. Balatro is not needed.
build/package.sh 0.1.0           # dist/BalatroLiveTracker-0.1.0.zip
```

| Path | What it is |
|---|---|
| `BalatroLiveTracker.json` | The mod's description for Steamodded. |
| `main.lua` | Entry point: loads the files below, the F4 key and the Config tab. |
| `src/progress.lua` | The counting. No UI, so it is tested without the game. |
| `src/ui.lua` | The tracker screens and the Options menu button. |
| `src/marks.lua` | The deck sticker. |
| `src/hud.lua` | The run panel. |
| `config.lua` | Default settings. |
| `localization/en-us.lua` | All text the mod adds. |
| `tests/` | Tests for the counting, run against a small fake of the game's data. |
| `build/package.sh` | Builds the release zip. |

GitHub Actions tests and packages the mod on each push to `main` and each pull request (the zip is
kept as a workflow artifact), and publishes it as a release when a `v*` tag is pushed.

## History

This project began as a separate desktop app that read the save file from outside the game. That
version has been retired in favour of the mod.

## Licence

Balatro LiveTracker is free software, released under the [GNU General Public License v3.0](LICENSE).

Balatro, its artwork, font and text belong to LocalThunk and Playstack. None of it is included here;
the mod uses it from your own copy of the game.
