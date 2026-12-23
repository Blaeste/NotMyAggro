<p align="center">
  <img src="logo-512.png" alt="Not My Aggro logo" width="128" height="128">
</p>

<h1 align="center">Not My Aggro</h1>

<p align="center">Your aggro on every enemy nameplate, for <b>Retail (Midnight, 12.1.7)</b> and <b>WoW Forever</b> (1.60.1).</p>

---

Not My Aggro shows how close you are to taking each monster, right on its nameplate: a thin bar, a glow, a percentage, or a bar with its percentage. 100% is the point where the monster turns on you.

The in-game interface is in English and French. This is a beta: dungeons are the main target, **raids are not tested yet**.

## Features

- **DPS / healer mode** (default): green is safe, yellow is a warning, red means it is on you.
- **Tank mode**, chosen by hand for each character: green means you hold it, yellow that your lead is shrinking, red and "LOST" that it is not on you, blue that another tank has it.
- **Warning threshold** from 60% to 95%.
- **"Not on tank" color** when a monster attacks another group member (needs group roles).
- **Position, size, opacity, colors and text size** are adjustable, with a live preview and a test mode.
- **Where to show**: everywhere or in instances only, and optionally on bosses only.
- **Bar texture**: game textures, plus LibSharedMedia ones when another addon provides it.
- **Never a silent blank**: the options and `/nma status` tell you why nothing is shown.
- **Game nameplates and Plater** are both supported.
- **Private**: no network, no chat, settings saved locally only.

## Limits set by the game

The game (Retail Midnight and WoW Forever) hides exact threat percentages from addons on nameplates. They are readable for your current target only.

| | Current target | Other monsters |
| --- | --- | --- |
| Percentage displayed | yes | yes |
| Bar turns yellow at your threshold | yes | yes |
| Text and glow turn yellow at your threshold | yes | no, only when you pass the tank's threat |
| Closest chaser's percentage (tank mode) | yes | no, the warning follows the game's own signal |

On bosses, the game may hide the percentage even on your target. With "Bosses only", some dungeon bosses are plain elites for the game: they are not recognized and show nothing.

## Installation

1. Download the latest release zip from the [Releases](../../releases) page.
2. Extract it so that you get `Interface/AddOns/NotMyAggro/` inside your `World of Warcraft/_retail_/` (Retail) or `World of Warcraft/_forever_/` (WoW Forever) folder.
3. Restart the game and type `/nma`.

## Commands

| Command | Description |
| --- | --- |
| `/nma` or `/notmyaggro` | Open / close the options |
| `/nma visual\|numeric\|both` | Choose the display |
| `/nma dps\|tank` | Play mode of this character |
| `/nma group\|always` | Show in a group only, or always |
| `/nma target` | Target only, on or off |
| `/nma instance` | In instances only, on or off |
| `/nma boss` | On bosses only, on or off |
| `/nma status` | Tell why nothing is shown |
| `/nma test` | Fake values on visible nameplates, out of combat |
| `/nma on\|off` | Enable or disable the addon |
| `/nma diag` | Threat log for bug reports, off by default |
| `/nma reset` | Reset the settings |

## Tests

`python tools/run_tests.py` runs the addon outside the game with Lua 5.1 and LuaJIT (needs `pip install lupa`).

## More addons from the same author

- [Bag Rat](https://github.com/Blaeste/BagRat): bags, bank and inventory sorting, with quest items marked keep or toss.

## License

MIT © Blaeste
