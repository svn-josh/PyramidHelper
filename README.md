# Pyramid Helper

An [AutoHotkey v2](https://www.autohotkey.com) macro with a small UI for **How They Build the Pyramids** (Steam).
It handles the repetitive mechanics: fast key mashing, rhythm timing, click-and-hold sequences, and the
"needle in the gold" timing bar.

<p align="center">
  <img src="docs/ui-timing-bar.png" alt="Timing Bar mode" width="260">
  <img src="docs/ui-click.png" alt="Hold Left Click mode" width="260">
  <img src="docs/ui-keys.png" alt="W / S mode" width="260">
</p>

## Modes

| Mode | What it does |
|---|---|
| **W / S – fast alternate** | Presses W, then S, over and over, as fast as you set it (default 10 ms → ~100 presses/sec). |
| **A / D – timed** | Presses A and D in an exact rhythm (default 400 ms between presses). |
| **Hold Left Click (x times)** | The hotkey arms it. Each press of **E** in game does one run: a delay, then *hold left click → release → pause*, repeated x times, then optionally a right-click hold. It stays armed for the next E. |
| **Custom keys** | Same as the key modes, with any two keys you choose. |
| **Timing Bar (auto click on gold)** | Watches the timing bar on screen and left-clicks when the white needle reaches the middle of the gold zone. It adapts as the bar gets faster, smaller and moves. |

![The in-game timing bar](docs/game-timing-bar.png)

## Install & run

1. Install **AutoHotkey v2** from <https://www.autohotkey.com>.
2. Download `PyramidHelper.ahk` (or clone this repo) and double-click it.
3. Pick a mode, go into the game and press **F6** to start or stop.
   You can also click **Start**; you then have 3 seconds to switch to the game.

Your settings are saved per mode in `PyramidHelper.ini` next to the script. Delete that file to go back to the defaults.

## Settings

### Key modes
- **Key 1 → Key 2 / Key 2 → Key 1 (ms):** time from one key press to the next. They can be different for an uneven rhythm, or tick *Same timing both ways*.
- **Hold each key (ms):** how long each key stays down. Raise it if the game misses presses.
- You can change the values while it runs; they apply immediately.

### Hold Left Click
| Setting | Default |
|---|---|
| Hold left click | 650 ms |
| Pause after release | 250 ms |
| Repeat | 4 times |
| Right click at end (0 = off) | 600 ms |
| Start when I press | `e` (leave empty to run once as soon as you press F6) |
| Delay after trigger | 50 ms |

### Timing Bar
- **Scan line Y / Bar X from–to:** the pixel row the script reads across the bar.
  **Auto (screen size)** calculates it for a 16:9 game filling the main monitor
  (2560×1440 → Y 1229, X 914–1646). Press **Show scan line** while the bar is visible: a red line
  appears for 3 s and should run through the middle of the bar.
- **Click early by (ms):** makes up for input lag. If hits land after the middle, raise it; if before, lower it.
- **Wait after a hit (ms):** a short pause so it doesn't click twice on the same pass.

How it works: it reads one row of pixels across the bar several hundred times a second. The gold zone is the
wide bright strip with orange in it, and the needle is the narrow white strip. From the needle's speed it
predicts the moment it reaches the zone centre and clicks then.

> **Note:** the game must run in **windowed or borderless** mode. In true fullscreen, Windows often returns a
> black screen image and the bar is never found.

## General
- **Pause when game window isn't focused:** stops input when you alt-tab, and starts again when you come back.
- **Start / Stop hotkey:** default **F6**, changeable in the UI.
- Timing uses Windows' 1 ms timer resolution and a high-precision clock, so intervals are accurate to about 1 ms.

## License
[MIT](LICENSE)

## Disclaimer
Use at your own risk and respect the game's rules and your co-op partners. This project is not affiliated with the game's developers.
