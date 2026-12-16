# Dragon Blaze Enhanced

A gameplay patch for Psikyo's Dragon Blaze that adds a 4th button for autofire.<br>
This repository holds only source, tools and notes. **No ROM data is included**; you patch your own legally owned dump.

> **Important:** on MiSTer, the enhanced core (`PsikyoSH2_Enhanced`, in [`mister/`](mister)) is required. With the stock PsikyoSH2 core, Button 4 does not work. Core source: [Enhanced-PsikyoSH2_MiSTer](https://github.com/IAmTheChuckster/Enhanced-PsikyoSH2_MiSTer).

| Button | Action |
|---|---|
| 1 | Shot (tap) / charge (hold) |
| 2 | Bomb |
| 3 | Launches the dragon. While it is out, hold to steer it (the rider moves at half speed, and buttons 1 and 4 still fire); tap to call it back |
| 4 | Autofire, Holding button 1 takes priority |

While the dragon is launched, your secondary shots keep firing, and enemy bullets passing through the dragon move at half speed.

Coins near you are pulled in. Kill enemies less than 1 second apart to build a score multiplier with no upper limit.

Coins you collect also fill a coin counter under your lives (silver 100, gold 200). When the boss dies the total is added to your score and shown in the middle of the screen under "BONUS" for 2 seconds, then the counter starts again. If you hit the boss core for the Technical Bonus, the payout is doubled at that moment and the total is shown with X2 under the game's own Technical Bonus banner.

When an enemy dies, nearby bullets turn into gold coins and set off a chain reaction through any bullets close to them.

## About

Why did I make this? Because it's fun and for my own personal research to see the capabilities of Claude.<br>
While Claude was used I put effort in making sure there are balanced gameplay.<br>
I did all the testing and planning.

## Change Notes

- Hold button 3 to steer the dragon while the rider moves at half speed
- Only a tap of button 3 calls the dragon back; holding it does not
- Enemy bullets slow to half speed while passing through the launched dragon
- Extra life every 500,000 points (up to 5 lives), with the extra life chime
- Build date and number on the start-up monitor screen
- Bullet cancels: when an enemy dies, bullets within 30 pixels turn into gold coins, chaining to any bullet within 24 pixels of a cancelled one
- Every shot that hits an enemy scores 1 point, times your multiplier
- You are invincible while your bomb is active
- Coin counter: silver coins add 100 and gold coins add 200; the total is added to your score when each boss dies and shown under a BONUS banner (paid double, shown with X2, if you hit the core for the Technical Bonus)
- Secondary shots keep firing while the dragon is launched, for all four characters
- Coins within about 80 pixels are pulled in and collected
- Score multiplier with no cap: each kill within 1 second of the last raises it; it is shown under the coin counter
- Button 4 autofires the shot, for both players
- Web patcher and `patch.py` turn `dragnblz.zip` into `dragnblzenh.zip`

## Patching the game

You need your own `dragnblz.zip`.

### Web Patcher

Open the **[Web Patcher](https://iamthechuckster.github.io/Dragon_Blaze_Enhanced/)** (`index.html`) and drop in `dragnblz.zip`, and download `dragnblzenh.zip`. Everything runs in your browser; nothing is uploaded.

### With Python

Put `dragnblz.zip` in `roms/` and run `python patch.py`. It writes `roms/dragnblzenh.zip`.

## MiSTer

Button 4 needs the modified core in `mister/`; the stock PsikyoSH2 core does not pass it to the game.

1. Copy the `.rbf` from `mister/` to `_Arcade/cores/`
2. Copy `mister/Dragon Blaze Enhanced.mra` to `_Arcade/`
3. Copy `dragnblzenh.zip` to `games/mame/`
4. Assign the buttons in the OSD under "Define joystick buttons"

## MAME

Button 4 needs to be added using a Lua script. Without it everything else still works.

1. Get the MAME romset, either from the web patcher ("Download MAME romset") or with `python patch.py --mame`, which writes `mame/dragnblz.zip`. Put it in MAME's `roms` folder, after backing up your original `dragnblz.zip`. MAME will warn about wrong checksums; that is expected.

2. Copy `dragnblz_button4.lua` (in `mame/`, or from the web patcher) to the same directory as MAME and run the following command:

   ```powershell
   .\mame.exe dragnblz -autoboot_script dragnblz_button4.lua -autoboot_delay 0
   ```

3. Button 4 is Left Shift for player 1 and W for player 2, or the 4th gamepad button. To change it, edit these lines in the script:

   ```lua
   local P1_BUTTON4 = "KEYCODE_LSHIFT OR JOYCODE_1_BUTTON4"
   local P2_BUTTON4 = "KEYCODE_W OR JOYCODE_2_BUTTON4"
   ```

## Testing

Tested with MAME 0.289 with a Lua script which is included in the patcher and tested on MiSTer FPGA

## Credits

- [IAmTheChuckster](https://github.com/IAmTheChuckster) — project, testing
- [Claude](https://claude.ai) (Anthropic) — reverse engineering, patch and patcher code
- The PsikyoSH2 MiSTer core developers — base of the modified core

## Disclaimer

This repository contains a fan-made patch for research and technical analysis. The repository does not intentionally distribute the original game ROM, executable, or game assets. Users must obtain their own copy of the original game. This project is unofficial and is not affiliated with, endorsed by, or authorized by **Psikyo** or its successors. All rights to the original game and its associated intellectual property remain with their respective rights holders. No license to third-party copyrighted material is granted by this repository.
