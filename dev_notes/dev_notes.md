# developer notes — Dragon Blaze Enhanced

Everything needed to rebuild this project, understand why it is built this way, and keep it updated. Add to this file whenever a patch, tool or finding changes (see [Keeping these notes updated](#keeping-these-notes-updated)).

## Current State (Build 25)

- **Build 25:** fixed a freeze on the score ranking / name entry screen. The coin number drawer sat in the zeros at 0x324FC, which are the tail of a pointer table the game reads there (0x324C8-0x32507). It is now part of the main block, which was shrunk with `bsr` calls. Leave 0x324FC-0x3251F zero. Test with `work/name.lua` (game over with a high score) whenever a new ROM gap is used.

`dragnblz.zip` → `dragnblzenh.zip`. The patched ROMs are renamed `2prog_h.u21` → `enhanced.u21` and `1prog_l.u22` → `enhanced.u22` (rename them back to test in MAME). Button 4 autofires the shot; button 1 held takes priority.

### Findings

Program image: `2prog_h.u21` (high words) and `1prog_l.u22` (low words), each word byte-swapped. ROM `0x780+` is copied to RAM `0x06000000` at boot.

| Item | Address |
|------|---------|
| Input read routine | ROM `0x297CC` (RAM `0x0602904C`) |
| Held inputs, P1 / P2 (active high; bit 3 = button 1) | `0x06066784` / `0x06066785` |
| Per-frame counter used for the autofire phase | `0x0607C538` |
| Autofire routine (unused vector table space, runs from ROM) | `0x200`–`0x247` |
| Checksum compensating word | `0x3F8` |

- `0x06060024` looks like a vblank counter but reads 0 at input time; using it held the shot solid.
- Button 4 arrives on input port 2 (`0x23000002`), bit 0 = P1, bit 1 = P2, active low.
- MiSTer: `.mra` config byte `A5` (bit 7) makes the modified core use the layout B1–B4, Start, Coin, Test, Service. The core change is in the `Arcade-PsikyoSH2_MiSTer` source (`rtl/hps2input.sv`).

### Build 2: dragon steering (hold button 3)

Source: `[repo]\src\dragon_steer.py`, at ROM `0x248`, wrapping the movement call at `0x06012B90` (movement routine `0x0601005E`).

- Player object P1 `0x06070EF4`: `+4/+8` X,Y (16.16), `+0x28..0x37` speeds, `+0x76` held inputs (bit 1 = button 3), `+0xC0` state, `+0x2F4/+0x2F8` dragon X,Y, `+0x2FC` anchor pointer.
- States: `0x10` mounted, `0x140` launching, `0x240` deployed, `0x840` returning, `0x1040` held mid-return. Steering is active in `0x200` and `0x1000`.
- Writing the dragon X,Y or the anchor does not stick: the true position is the animation node at `*(anchor+32)`, `+28/+32`.
- To watch RAM writes in MAME, run with `-nodrc`.
- Build 5, coin magnet and multiplier: `[repo]\src\extras.s` at ROM `0x32520` (unused zeros up to `0x32987`, outside the boot checksum). Assemble in WSL with `sh-elf-as --isa=sh2 -big`.
- Items: array `0x06071558`, 92 bytes each; active indices `0x06082644`, count `0x06082844`; `+4/+8` X,Y, `+0x3A` collected, `+0x3C` type (low nibble 3 or 4 = coin).
- Score: player object `+0x40`. Kill points are added at `0x06009376` (once per enemy). HUD draws the score from `0x0600FDE8`; sprite draw is `0x0600FE22` (record, x, y counted from the bottom, palette, priority on stack). "Continue?" digits: 12-byte records at ROM `0x6A34C`, multiply sign tile `0x90AD`.
- Coins fall at up to about 5 px per frame, so the magnet pull (`PULL`, 9) must stay well above that. Radius is `RANGE`, 80.
- Standard MAME: `mame\dragnblz_button4.lua` feeds button 4 into bit 8 (P1) / bit 9 (P2) of the 32-bit input read at `0x03000000`. `patch.py --mame` writes the set with original file names. Scripts run with `-autoboot_script` have a sandboxed environment, separate from `_G` in files they `dofile`.
- Build 9, secondary shots: the player update calls `0x0601A12C` (secondary, per-character table at `0x060302E4`) only when state bit `0x40` is clear (mounted). The `bf` at `0x06012B84` is NOPed. It needs shot power (player `+0x74`) of 2 or more. Character id is player `+0x72`, 1-4.
- Build 10, BONUS READY: the six boss core records (ROM `0xA851C 0xADCE8 0xB6AAC 0xBBD38 0xBDF14 0xC571C`: 1 HP, 30000 points). Enemy objects are `0x0608037C` + n*0x400, record pointer at `+0x58`. A core is hittable while u16 `+0x28` is 1 and u32 `+0x3C` is not zero. Gothic letters: tile `0x9170` = A.
- Build 11, bullet cancels: kills queue a circle in `0x060FF000` (128 entries; head/tail at `0x060FFE20`), processed 6 per call from the per-player frame hook. Bullets: count `0x06070ED4`, indices `0x06070BD4`; setting u16 `+0x4C` removes one. Items spawn with `0x06020988`(r4=descriptor, r5=x, r6=y, r7=0, 0 on stack); gold coin descriptor ROM `0x9CFA0`. Enemy position: object `+0x30/+0x32`.
- Build 12, extra life every 500,000: next threshold per player at `0x060FFE28`, capped at 5 lives. The game has its own one-time extend (threshold in player `+0xAC`, 600000 by default, code at `0x0601256E`), left as is. Also fixes `per_frame` passing a clobbered r4 on after the bullet cascade.
- Build 13: the 2P multiplier is mirrored to the right edge (`P2_RIGHT` in extras.s).
- Build 14, countdown: the core opens a fixed time after the boss's final-phase object appears. Records / frames: `0xA8500` 676, `0xADCCC` 613, `0xB78B0` 866, `0xBD16C` 763, `0xBDEF8` 2047. Boss 6's core (`0xC571C`) spawns with the final phase and waits for a signal that never came without damage, so it has no countdown. State at `0x060FFE30`. Code is split: `.text` at `0x32520` (now full), `.low` at `0x360`, `.tab` at `0xE8`.
- Build 15, bomb invincibility: the player hit routine (`0x060178FA`) ignores hits while player `+0x80` > 0, `+0x82` == 2 or `+0x8C` != 0. Its `+0x8C` test now calls ROM `0x1E8`, which also rejects while u16 `+0xC0` & 3 (bomb active). Note SH-2: no PC-relative load in a delay slot.
- Build 24: the monitor screen line is centred in the circle (x 44, one space) and reads BUILD 24.
- Build 23: the game has a score extend of its own (routine at `0x0601256E`: threshold at player `+0xAC`, adds a life with no limit, chime = `jmp 0x0602A5B0` with r4=114). With our extend it could reach 6 lives, and a fifth spare icon lands on the 2P side, so `extend` now also holds lives at MAXLIVES every frame, and plays the same chime when it gives a life.
- Build 23: `2026-12-16  BUILD 23` on the start-up monitor screen (both regions). The string is in `src/extras.s` (`str_build`), change it with each build. Routine `info` is at the end of the `0x32520` gap (string in the `0x3124C` gap), which is now completely full. Do not use the vector area below `0x200` (the recall routine is at `0x120`) or the zero spots at `0x3242C`/`0x32474` (read as data); the screen's frame loop calls it through the literal at `0x06000AFC` (instructions at `0x06000A70`).
- Build 22: the Technical Bonus never goes through the kill routine (the core is destroyed together with the boss, so no last-form kill follows). The game awards it in the routine at `0x06015EF4` (adds the record score, 30000, at `0x06015F4A`, r5 = player, r14 = player; nothing else calls it in a playthrough). Its `mov #64,r0 / mov.l @(r0,r14),r2 / cmp/gt r6,r2` are replaced by `mov.w @(lit),r1 / jsr @r1 / nop` with the literal in the padding word `0x06015FAA`; `techb` (ROM `0x3C0`) sets flag 1 for both players and flag 2 for this player, and redoes the three instructions. The payout then runs in the next HUD frame and the banner shows just the total and X2 at y 150 (under the game's banner). The core table was dropped from `bossk` (now only the 7 last forms).
- Build 21, boss-kill payout and TECHNICAL BONUS: `bossk` (called from `on_kill`) looks the enemy data record up in a table of 13 (ROM `0x3124C`): the 7 last forms of the bosses (`0xA8500 0xADCCC 0xB78B0 0xBD16C 0xBDEF8 0xC5E18 0xCC44C`, each killed 0.3 to 0.5 s of play before the stage byte `0x060669C2` changes, which is how the old payout worked) set flag 1 in both players' coin state (+8, now 24 bytes per player); the 6 cores (`0xA851C 0xADCE8 0xB6AAC 0xBBD38 0xBDF14 0xC571C`, score 30000) set flag 2 for the killer. `pay` (in the HUD hook) adds the coins to the score at flag 1, doubled with flag 2, and starts the banner (total at +12, frames at +16, kind at +20). The banner draws "BONUS"/"TECHNICAL BONUS" and the total in the Gothic font (digits follow Z), with "X2" for the Technical Bonus. New code sits in gaps nothing reads (checked by read/write taps over two stages): `0x311C0` (64), `0x3124C` (52), `0x312B4` (212), `0x324FC` (36).
- Build 20: fixes kills not scoring (Builds 18-19). `on_kill` is entered with r1 = the score address; the Build 18 cap check loaded the cap into r1, so the points were stored at address 0x7FFF. r1 is now saved around the compare.
- Build 19, BONUS banner: the payout in `coin_hud` also stores the total (+12) and SHOW=120 frames (+16) in the 20-byte per-player coin state, and each frame while it runs calls `banner` (ROM `.low`), which draws "BONUS" in the Gothic font (tile 0x9170 = A, built on the stack, x from 85, 11 apart, y 190) and the number below it with `num` (centred: r5 = 117, 4 pixels less per extra digit); 2P sits 48 lower. `coin_get` moved into the main section, leaving a stub at 0x360. Sprite records cannot be scaled: rec word 1 (`0x0400`) is the height, bit 24 of the second long makes a sprite 2 tiles wide, bit 31 flips it; nothing zooms.
- Build 18: the multiplier cap is gone (`MAXMULT` 0x7FFF, the u16 at `0x060FFE10`); the HUD splits the number into digits on the stack so it grows leftwards (1P) / starts further left (2P) as it gets longer.
- Build 17, coin counter (replaces the Build 10/14 BONUS READY and countdown code, removed for space): coin pickup at `0x060187A0` (r12 = 100 silver / 200 gold) calls ROM `0x360` via the literal at `0x060187FE`. State per player at `0x060FFE40` (+12 for 2P): coins, last score, stage. Paid into the score when the stage byte `0x060669C2` changes; cleared if the score drops.
- Build 16, tick points: enemy damage is applied at `0x06017C6E` (enemy `+0x54` HP, `+0x65` shot owner, r13 = player); routine at ROM `0xE8` (literal at `0x1F8`) adds max(1, multiplier) to the score. To make room, boss cores are now recognised by their stat record scoring 30000 (only those six), and the countdown tables moved into `.text`.
- Multiplier state: `0x060FFE10` (P1), `0x060FFE14` (P2): u16 multiplier, u16 frames left.
- Build 4, bullet slowdown: `[repo]\src\bullet_slow.py` at ROM `0x30`, called from the enemy bullet routine (`0x060191C0`, hook at `0x06019278`). Bullets: `0x06068DD4` + n*84, `+4/+8` X,Y, `+40/+44` velocity. Player 2 object is `0x060711FC`. Hit box is 22 px either side of the dragon centre.
- Build 3, tap-to-recall: `[repo]\src\dragon_tap.py` at ROM `0x120`. While deployed it hides button 3 from the dragon handler (`0x06012228`) and fakes a press when it is released within 12 frames. Hold counters: `0x060FFE00` (P1), `0x060FFE01` (P2).

### File Locations & Responsibilities

| File | Location | Role |
|------|----------|------|
| `index.html` | `[repo]\index.html` | **Primary patcher (web)** — browser-based UI + patching logic. Starts as a reference copy from another project. |
| `patch.py` | `[repo]\patch.py` | **Python CLI patcher** — **required for every project**, from Build 1. Implemented in `src/patch.py` and deployed to repo root. Must mirror `index.html` exactly (same constants, patch table, interleave/checksum logic) and produce an output ZIP with the same filenames and CRCs; any divergence is a bug. The ZIPs themselves do not need to be identical. Supports `--write-web` to regenerate `index.html`'s CONFIGURATION block from the `.mra` and patch data. Ships as an empty file. |
| `mister/[game].mra` | `[repo]\mister\` | **MiSTer core definition** — the real file is placed here before the project starts (see [MRA as Source of Truth](#mra-as-source-of-truth)). `example.mra` is only there for GitHub; do not use it as a source for the game. |
| `dev_notes/dev_notes.md` | `[repo]\dev_notes\` | **These notes.** |
| `src/` | `[repo]\src\` | **Patch scripts you create** (CLI patcher, helpers, patch generators). Tracked in git. Not for ROM files. |
| `roms/` | `[repo]\roms\` | **Source romset.** Git-ignored. |
| `.claude/` | `[repo]\.claude\` | Claude temp/work files. Git-ignored. |
| `work/` | `[repo]\work\` | Your scratch folder. Git-ignored. |

## Starting a New Project

Start with the game's real `.mra` in `[repo]\mister\` and a reference web patcher from another project as `index.html`. Every game-specific value in that patcher belongs to the other game until you replace it, so work through this whole list. The constants named below live in the CONFIGURATION section at the top of `<script id="core">`.

1. **Check the `.mra`** — confirm the real core definition is in place and read the game name, ROM list, CRCs and `<rom zip="...">` from it. Also review the reference patcher's logic (interleave, footer, checksums, EEPROM handling), not just its constants, since it was written for a different game.
2. **Set the identity constants** — `GAME_NAME`, `GAME_SHORT`, `ROMSET_NAME`, `PATCHED_ZIP_NAME` (must equal the `.mra` `<rom zip="...">` value), `MRA_NAME` (must equal the `.mra` filename).
3. **Set `BUILD = 1`** — the template ships at `0`.
4. **Fill `FILES`** — name, size and CRC32 for each file in the original romset.
5. **Fill `PATCHED`** — the files that get patched, and `OUT_NAMES` — their renamed output names.
6. **Fill `PATCHES`** — byte-level patches as `[address, old hex, new hex, description]`. Add `FOOTER` and `CHECKSUM_FILL` if the game needs them.
7. **Set `MRA_TEMPLATE`** — a direct copy of the `.mra` file content.
8. **Implement `patch.py`** — see the file table above.
9. **Update the `.mra` `<name>`** — date and build number (see [MRA Date Field](#mra-date-field)).
10. **Add the source romset** to `[repo]\roms\` and run [Testing](#testing).
11. **Update `README.md`** — project details (game, patch description, MAME version tested), and replace the template bullets in Change Notes with a **Build 1** entry.
12. **Update this file's** current-state sections.

## Patcher Notes

- **File matching is by CRC32 + size, not by name.** The `.mra`'s part names generally differ from the source romset's file names — for example, a `cv1k` `.mra` may name its parts `cv01-u34fever.bin` while the MAME source ships `cv01-u34.bin`. `index.html`'s `pickEntries()` already falls back to a CRC match for exactly this case; `patch.py` must match that behaviour.
- **Names inside the output ZIP come from the `.mra`**, not from the source romset. That is what makes MiSTer able to find the parts. In the current design this is the `OUT_NAMES` map (source name → `.mra` part name).

### Gotchas in the template `index.html`

A patcher copied from another project may differ; check these against the one in use.

1. **The footer patch always fires.** `applyPatches()` appends `footerPatch()` unconditionally. With `FOOTER = [0x000000, ""]` it throws `footer text too long`.
2. **The build path requires two program ROMs.** `build()` throws `Need two program ROMs to patch` unless `PATCHED` has at least two entries.
3. **The interleave code is game-specific.** `applyPatches()` hardcodes a two-file even/odd interleave, while a `cv1k` `.mra` such as `example.mra` declares `<interleave output="16">`.
4. **`mraText()` cannot rewrite a part name that already carries the output name.** It builds its regex from the *source* name — `<part name="cv01-u34(?:patched)?\.bin"`. A `.mra` that already holds the output names is not matched, so its CRC is not refreshed and a stale value ships silently.

## Testing

Run this on every project once `index.html` and `patch.py` are updated for the game.

**Phase 1: source ROM (before any patching)**

1. **Place the source romset** (`<romset>.zip`) in `[repo]\roms\`.
2. **Copy it** to `\\wsl$\Ubuntu-24.04\home\mame_dev\mame\roms\`.
3. **Run headless MAME** as `mame_dev`, using a build suited to the target hardware (PowerShell equivalent available):
   ```bash
   wsl -d Ubuntu-24.04 -u mame_dev /home/mame_dev/mame/bin/<mame_binary> <romset_name> -rompath /home/mame_dev/mame/roms -skip_gameinfo -str 10 -video none -sound none
   ```
4. **Confirm it boots and runs** — this proves the romset and MAME setup are good.

**Phase 2: patched ROM**

5. **Open `index.html`** in a browser, load the romset, check all files pass CRC/SHA-1, and download the complete romset.
6. **Run `python patch.py`** on the same source; its output ZIP must hold the same filenames and CRCs as the web patcher's.
7. **Rename for MAME** — see [Output Naming](#output-naming--build-number).
8. **Copy the renamed ZIP** to the WSL MAME roms folder and run it with the MAME setname, not the `.mra` `<setname>`.
9. **Compare to the `.mra`** — CRCs, ROM names and interleave structure match, and the gameplay patches work.
10. **Regression test** — compare source and patched behaviour (scores, mechanics, etc.), and check that MiSTer loads the `.mra` against the output ZIP.

## Patch Update Workflow

When a new patch or patcher change is made:

1. **Update `index.html`** — `FILES`, `PATCHES`, `PATCHED`, `OUT_NAMES`, `MRA_TEMPLATE`, `BUILD`, `FOOTER`, `CHECKSUM_FILL`
2. **Update `patch.py`** — apply identical changes
3. **Update `mister/[game].mra`** — keep in sync with `MRA_TEMPLATE` (CRCs, `<name>` date/build)
4. **Increment `BUILD`** — both patchers get the new build number
5. **Verify** — run [Testing](#testing)
6. **Commit** — see [Commit discipline](#commit-discipline)
7. **Update `README.md` Change Notes** — add a Build entry
8. **Update this file's** current-state sections

## Output Naming & Build Number

- **Output ZIP:** named **exactly** from the `.mra` `<rom zip="...">` attribute (e.g. `dfeveronfever.zip`), with no suffixes, prefixes or build numbers. `PATCHED_ZIP_NAME` must match it, or MiSTer will not pick up the file.
- **Internal ROM names:** renamed to match the `.mra` `<part name="...">` entries (e.g. `cv01-u34.bin` → `cv01-u34fever.bin`).
- **Compression:** Deflate. The browser's default level, as used by the template's `zipItems()`, is acceptable; it does not need to be maximum or match the source ZIP.
- **MAME renaming:** MAME expects the original romset ZIP name and internal file names. Before testing in MAME, rename the output ZIP back to the MAME romset name, and its internal files too (e.g. `cv01-u34fever.bin` → `cv01-u34.bin`).
- **Output MRA:** `[game].mra`, updated each build.
- **`BUILD` constant:** starts at `0` (template) and goes up by 1 each patcher update. Used only in the MRA `<name>` field and patcher UI.

## Rules

### Path Conventions (Repo-Relative Paths Only)

**All temporary and work folders live inside the repo, and repo files are referred to with repo-relative paths.** `[repo]` means the root of this repository, wherever it lives on the current machine; it is not a literal folder name.

| Rule | Correct | Wrong |
|------|---------|-------|
| Write temp/work output inside the repo | `[repo]\work\` | `d:\repo name\work\` |
| Reference a repo file in notes, docs, code or prompts | `[repo]\index.html` | `D:\GitHub\Arcade_Template\index.html` |
| Reference a repo folder | `[repo]\mister\` | `C:\Users\<you>\...\mister\` |

- **Reason:** the template is cloned into different folders on different machines, and a hardcoded path breaks it.
- **Temp/work files** go under `[repo]\.claude\` or `[repo]\work\` and are never committed.
- **In code,** resolve paths relative to the script's own location (e.g. `Path(__file__).parent / "roms"`), never the current working directory.
- **Exception:** external toolchain paths, such as the WSL MAME install, stay as written.

### MRA Date Field

All projects use the **current system date**, updated on every build. The **date format is decided during the project**; once chosen, use it consistently (e.g. `[game] (<date> Build N)`). If the patcher reads the date back from the `<name>` (the template's `mraDate()` expects `YY/MM/DD`), update that code to match.

### CRC Synchronization

When patchers produce files with new CRCs, update the `.mra` `<part>` entries to the same values. They describe the post-patch ROM files.

### MRA as Source of Truth

The `.mra` is the authoritative source for:

- Game name, manufacturer, year, category, rotation, MAME version
- Button mappings, DIP switch definitions
- ROM interleave structure, memory maps, part names and CRCs
- NVRAM/high-score configuration
- Output ZIP filename

Take patcher constants (`PATCHED_ZIP_NAME`, `MRA_NAME`, `MRA_TEMPLATE`) from the `.mra`; don't invent them separately.

## Keeping These Notes Updated

| Source | Holds | Audience |
|------|-------|----------|
| `README.md` → **Change Notes** | Concise changelog | Someone browsing the repo on GitHub |
| Commit history (`git log`) | Engineering record: what changed, why, gotchas | Someone taking over, or you returning months later |
| This file | The project *as it stands*: structure, paths, workflow, findings | Anyone working on it today |

Don't duplicate content between them.

**Ignore the template's own commits.** Commits made to the Arcade Template repo are not part of any game project's history; don't read them as build records. A project's history starts with its own first commit.

**README Change Notes entry format:**

```
### Build <N> — <date>

- What changed
- Why it changed
```

### Commit discipline

- **One build = one logical commit** where practical. If a build needs several, name the build number in each.
- **Commit messages** state *what* changed in the subject and *why* in the body, including gotchas.
- **Never commit ROM data.** Only `roms/keep` is tracked, so the folder survives a clone.
