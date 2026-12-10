# Dragon Blaze Enhanced

A gameplay patch for Psikyo's Dragon Blaze that adds a 4th button for autofire.<br>
This repository holds only source, tools and notes. **No ROM data is included**; you patch your own legally owned dump.

| Button | Action |
|---|---|
| 1 | Shot (tap) / charge (hold), unchanged |
| 2, 3 | Unchanged |
| 4 | Autofire, 2 frames on and 2 frames off. Holding button 1 takes priority |

## About

Why did I make this? Because it's fun and for my own personal research to see the capabilities of Claude.<br>
While Claude was used I put effort in making sure there are balanced gameplay.<br>
I did all the testing and planning.

## Change Notes

### Build 1 — 2026-12-10

- Button 4 autofires the shot, for both players
- Web patcher and `patch.py` turn `dragnblz.zip` into `dragnblzenh.zip`

## Patching the game

You need your own `dragnblz.zip`.

### Web Patcher

Open `index.html` in a browser, drop in `dragnblz.zip`, and download `dragnblzenh.zip`. Everything runs in your browser; nothing is uploaded.

### With Python

Put `dragnblz.zip` in `roms/` and run `python patch.py`. It writes `roms/dragnblzenh.zip`.

## MiSTer

Button 4 needs the modified core in `core/`; the stock PsikyoSH2 core does not pass it to the game.

1. Copy the `.rbf` from `core/` to `_Arcade/cores/`
2. Copy `mister/Dragon Blaze Enhanced.mra` to `_Arcade/`
3. Copy `dragnblzenh.zip` to `games/mame/`
4. Assign the buttons in the OSD under "Define joystick buttons"

## Testing

Tested with MAME 0.289, with button 4 injected by a script (MAME has no 4th button for this game). Not yet tested on MiSTer hardware or a PCB.

## Credits

- [IAmTheChuckster](https://github.com/IAmTheChuckster) — project, testing
- [Claude](https://claude.ai) (Anthropic) — reverse engineering, patch and patcher code
- The PsikyoSH2 MiSTer core developers — base of the modified core

## Disclaimer

This repository contains a fan-made patch for research and technical analysis. The repository does not intentionally distribute the original game ROM, executable, or game assets. Users must obtain their own copy of the original game. This project is unofficial and is not affiliated with, endorsed by, or authorized by **Psikyo** or its successors. All rights to the original game and its associated intellectual property remain with their respective rights holders. No license to third-party copyrighted material is granted by this repository.
