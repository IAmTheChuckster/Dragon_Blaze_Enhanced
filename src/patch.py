#!/usr/bin/env python3
"""Dragon Blaze Enhanced patcher: dragnblz.zip -> dragnblzenh.zip

Adds a 4th button that autofires the shot (2 frames on, 2 frames off).
Holding button 1 takes priority, so tap and charge behave as before.
Button 4 is read from input port 2 (0x23000002), bit 0 = P1, bit 1 = P2,
active low. That needs the PsikyoSH2_Enhanced core.

Holding button 3 while the dragon is out steers the dragon with the joystick
and moves the rider at half speed (routine source: src/dragon_steer.py).
Only a tap recalls the dragon; holding never does (src/dragon_tap.py).
Enemy bullets move at half speed while passing through a launched dragon
(src/bullet_slow.py).
Nearby coins are pulled in, and quick kills build a score multiplier up to x64
that is shown under the score (src/extras.s).

usage: python patch.py [dragnblz.zip] [-o dragnblzenh.zip]
       python patch.py --mame           write mame/dragnblz.zip for standard MAME
       python patch.py --write-web      regenerate index.html's configuration
"""
import argparse, hashlib, json, re, sys, zipfile, zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "src" else HERE

BUILD = 7
SOURCE_ZIP = "dragnblz.zip"
OUTPUT_ZIP = "dragnblzenh.zip"
MRA_NAME = "Dragon Blaze Enhanced.mra"
MAME_ZIP = "dragnblz.zip"              # MAME needs the original set and file names
LUA_NAME = "dragnblz_button4.lua"      # adds button 4 to standard MAME

# name: (size, crc32, sha1) of the original romset
FILES = {
    "10h.u59": (2097152, "30e304c4", "1d866276bfe7f7524306a880d225aaf11ac2e5dd"),
    "10l.u58": (2097152, "a3f5c7f8", "d17478ca3e7ef46270f350ffa35d43acb05b1185"),
    "1h.u12": (2097152, "23cb46b7", "005b7cc40eea103688a64a72c219c7535970dbfb"),
    "1l.u4": (2097152, "c2eb565c", "07e41b36cc03a87f28d091754fdb0d1a7316a532"),
    "1prog_l.u22": (524288, "95d6fd02", "2b2830e7fa66cbd13666191762bfddc40571caec"),
    "2h.u13": (2097152, "b75f59ec", "a6cde94bc972e46e54c962fde49fc2174b312882"),
    "2l.u5": (2097152, "bc256aea", "1f1d678e8a63513a95f296b8a07d2ea485d1e53f"),
    "2prog_h.u21": (524288, "fc5eade8", "e5d05543641e4a3900b0d42e0d5f75734683d635"),
    "3h.u14": (2097152, "abe5cbbf", "c2fb1d8ea8772572c08b36496cf9fc5b91cf848b"),
    "3l.u6": (2097152, "4284f008", "610b13304043411b3088fd4299b3cb0a4d8b0cc2"),
    "4h.u15": (2097152, "0ab0a12a", "1b29b6dc79e69edb56634517365d0ee8e6ea78ae"),
    "4l.u7": (2097152, "c9fcf2e5", "7cecdf3406da11289b54aaf58d12883ddfdc5e6b"),
    "5h.u16": (2097152, "5450fbca", "7a804263549cea951782a67855e69cb8cb417e98"),
    "5l.u8": (2097152, "68d03ccf", "d2bf6da5fa6e346b05872ed9616ffe51c3768f50"),
    "6h.u2": (2097152, "7362f929", "9ced06202e3f104d30377aeef489021d26e87f73"),
    "6l.u1": (2097152, "8b52c90b", "e1067ef252870787e46c62015e5778b4e641e68d"),
    "7h.u20": (2097152, "44b7b9cc", "3f8122b62ea1183d9fb3aad32d0e47bd32244f87"),
    "7l.u19": (2097152, "b4f4d86e", "2ad786c5626c98e6943ae05688a1b66307ceac84"),
    "8h.u29": (2097152, "3edb508a", "72b07fb34a94cc127de02070604b1ff31f3d46c7"),
    "8l.u28": (2097152, "cd079f89", "49c46eb36bc0458428a7fad3fe622f5ed974073b"),
    "9h.u42": (2097152, "bc61998a", "75dbefe712104c64576196c27c25dbed59ae3923"),
    "9l.u41": (2097152, "0b53cd78", "e2071d9fe6c7be4e289b491587ab431c164e59da"),
    "eeprom-dragnblz.u44": (256, "46e85da9", "673cf974fd23a20e6bfa7b2b234206d550011f54"),
    "snd0.u52": (2097152, "7fd1b225", "6aa61021ada51393bbb34fd1aea00b8feccc8197"),
}

# The two program ROMs: high words first, then low words
PATCHED = ["2prog_h.u21", "1prog_l.u22"]
# Names of the patched ROMs in the output zip (must match the .mra)
OUT_NAMES = {"2prog_h.u21": "enhanced.u21", "1prog_l.u22": "enhanced.u22"}

# (address in the assembled program, original bytes, new bytes, description)
PATCHES = [
    (0x000030, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "2f462f562f66e600d4279049014e92482128891590466543350c51e16252312841118900611bd2223127890951e25251312841118900611bd21e31278900e601d41a902d014e922c21288915902a6543350c51e16252312841118900611bd2143127890951e25251312841118900611bd21031278900e60153ea26688900432152e1323c1e2153eb26688900432151e2313c1e1253eb66f665f664f6000be04600c01f0002f4000906070ef4060711fc0016000000160000",
     "bullet slowdown routine"),
    (0x000120, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "2fe62fd62fc64f226e43d129410b64e3d128410b64e3d128410b64e3e0760dede0780cedd326d1273e10890073016230622c903b01ee953a2158892960d3c802891760c3c8028b02e201a006000922288903e10c3217890072012320e1fd65d32519e0760e5565c32519e0780e55a01100092228890ce10c3217890960d3cb026503e0760e5565c3e1fd2519e0780e55e2002320d109410b64e3e0760ed5e0780ec54f266cf66df6000b6ef600c002000003260006011f52060120a406012228060ffe0006070ef4",
     "tap-to-recall routine (button 3)"),
    (0x000200, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "d30e6d306dd773016e306ee7730164306447d10b6112e00221088b096043c8018901e0082d0b6043c8028901e0082e0bd10421d0710121e0000beb00230000000607c53806066784",
     "autofire routine in the unused vector table space"),
    (0x000248, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "2fe62fd62fc64f226e43e07600edc802896e907401ee927321288969d13c6111611de20a31278963e07e00edc8108b5f5de15ce2d137410b64e351e131d8412131dc1e1151e231c8412131cc1e12e07607ed55ea56eb6073c8c08903c830890155ed56ec905303ee2338893c543824488939514752486073c8208900315cc81089003158c8808900326cc84089003268903803ee9037053d452835178b0061539032053d452831578b006153902d053d452835278b0062539028053d452832578b00625314171428902103ee65134529e030035565234529e0320355901165e3350c251215214f266cf66df6000b6ef664e34f266cf66df6d106412b6ef600c0120002f403000088008a008c008e02fc060600000601005e",
     "dragon steering routine (hold button 3)"),
    (0x0132A8, "ba1364e3baba64e3bb7a64e3",
               "000900090009000900090009",
     "player update: calls moved into the tap-to-recall routine"),
    (0x013348, "06011964",
               "00000120",
     "player update: address of the tap-to-recall routine"),
    (0x0199F8, "53eae04652e1323c1e2153eb51e2313c1e12",
               "d102410b0009a00400090009000000300009",
     "enemy bullet update: call the bullet slowdown routine"),
    (0x032600, "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
               "2f462f862f962fa62fb6d167d26734208900710485112008890570ff811120088b01e0002101e03c014d41158b46e07e004dc8208b42d85e6881d95e48158b3d78ff6195e25c212f0a1ad15b3a1ce03a01ad21188bf2e04401ad21188beee03c00adc90f8803890188048be78542610385a231088544620385a43208211f031a222f0b1a33bc9b8033b789d7e3096b3b31378b00613331b3890061b332378b00623332b3890062b34128422850a1301c1a0150a2302c1a02afc000096bf66af669f668f6d13d412b64f60037031a62534208d035320c8521200889056021884089037001a0010009e00122010307031ae03c81216012330c2132d231422b000961f252f2321c85224f222f862f962fa62fb668036583e04004ee9635d120410be700d121d2213e20890071046911e00239038b1078a4c716b0196403ea00e00a39038b0279f6affa7a012aa88901b00964a3b00764936bf66af669f668f64f26000b0009e00c240f041ad00c340c4f226583960be700e0022f06d10a410b00097f044f26000b780c012e0640010a00090000040010000000000090ad0006a34c0600f91e0600fe22060ffe1006070ef40608284406082644060715580601196406009382",
     "coin magnet and score multiplier routines"),
    (0x009AF6, "600d0037001a6312330c",
               "d201422b600d000326ca",
     "kill score: apply the multiplier"),
    (0x010568, "9650e70063f255f2353c85526503e040bd9104ee",
               "d302430b0009a005000900090003270000090009",
     "HUD: draw the multiplier with the score"),
    (0x0003F8, "ffffffff",
               "b68c0b37",
     "compensating word so the boot ROM checksum is unchanged"),
    (0x013368, "0601005e",
               "00000248",
     "player update: call the dragon steering routine"),
    (0x029802, "6d30d2316dd722d0eb006e106ee7d33023e0",
               "d232420b0009000900090009000900090009",
     "input read: call the autofire routine"),
    (0x0298CC, "06066784",
               "00000200",
     "input read: address of the autofire routine"),
]


def join(high, low):
    """Build the 32-bit program image; each ROM stores its words byte-swapped."""
    prog = bytearray(len(high) * 2)
    prog[0::4], prog[1::4] = high[1::2], high[0::2]
    prog[2::4], prog[3::4] = low[1::2], low[0::2]
    return prog


def split(prog):
    high, low = bytearray(len(prog) // 2), bytearray(len(prog) // 2)
    high[1::2], high[0::2] = prog[0::4], prog[1::4]
    low[1::2], low[0::2] = prog[2::4], prog[3::4]
    return bytes(high), bytes(low)


def apply_patches(high, low):
    prog = join(high, low)
    for addr, old, new, desc in PATCHES:
        old, new = bytes.fromhex(old), bytes.fromhex(new)
        if len(old) != len(new) or prog[addr:addr + len(old)] != old:
            sys.exit(f"{addr:#x} ({desc}): original bytes not found")
        prog[addr:addr + len(new)] = new
    return split(prog)


def read_romset(path):
    """Match files by size and CRC32, so renamed or sub-folder entries work."""
    found = {}
    with zipfile.ZipFile(path) as z:
        by_key = {(i.file_size, f"{i.CRC:08x}"): i for i in z.infolist()}
        for name, (size, crc, sha1) in FILES.items():
            info = by_key.get((size, crc))
            if info:
                data = z.read(info)
                if hashlib.sha1(data).hexdigest() == sha1:
                    found[name] = data
    missing = [n for n in FILES if n not in found]
    if missing:
        sys.exit(f"{path} is not the expected romset. Missing or wrong: {', '.join(missing)}")
    return found


def write_web():
    mra = (ROOT / "mister" / MRA_NAME).read_text(encoding="utf-8").replace("\r\n", "\n")
    assert "`" not in mra and "${" not in mra
    lua = (ROOT / "mame" / LUA_NAME).read_text(encoding="utf-8").replace("\r\n", "\n")
    config = "\n".join([
        f"const BUILD = {BUILD};",
        f"const PATCHED_ZIP_NAME = {json.dumps(OUTPUT_ZIP)};",
        f"const MRA_NAME = {json.dumps(MRA_NAME)};",
        "const FILES = " + json.dumps({k: list(v) for k, v in FILES.items()}, indent=2) + ";",
        f"const PATCHED = {json.dumps(PATCHED)};",
        f"const OUT_NAMES = {json.dumps(OUT_NAMES)};",
        "const PATCHES = " + json.dumps([list(p) for p in PATCHES], indent=2) + ";",
        f"const MRA_TEMPLATE = `{mra}`;",
        f"const MAME_ZIP_NAME = {json.dumps(MAME_ZIP)};",
        f"const LUA_NAME = {json.dumps(LUA_NAME)};",
        f"const LUA_SCRIPT = {json.dumps(lua)};",
    ])
    page = ROOT / "index.html"
    text, n = re.subn(r"(// BEGIN GENERATED\n).*?(// END GENERATED)",
                      lambda m: m[1] + config + "\n" + m[2], page.read_text(encoding="utf-8"), flags=re.S)
    if n != 1:
        sys.exit("index.html: generated block not found")
    page.write_text(text, encoding="utf-8", newline="\n")
    print("index.html updated")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("source", nargs="?", default=ROOT / "roms" / SOURCE_ZIP, type=Path)
    ap.add_argument("-o", "--output", type=Path)
    ap.add_argument("--mame", action="store_true", help="build the romset for standard MAME")
    ap.add_argument("--write-web", action="store_true")
    args = ap.parse_args()
    if args.write_web:
        return write_web()
    if args.output is None:
        args.output = ROOT / "mame" / MAME_ZIP if args.mame else ROOT / "roms" / OUTPUT_ZIP
    out_names = {} if args.mame else OUT_NAMES
    if args.source.resolve() == args.output.resolve():
        sys.exit("Output must not overwrite the source romset.")
    files = read_romset(args.source)
    files.update(zip(PATCHED, apply_patches(files[PATCHED[0]], files[PATCHED[1]])))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.output, "w", zipfile.ZIP_DEFLATED) as z:
        for name in FILES:
            z.writestr(zipfile.ZipInfo(out_names.get(name, name), (1996, 12, 24, 23, 32, 0)), files[name], zipfile.ZIP_DEFLATED)
    for name in PATCHED:
        print(f"{out_names.get(name, name)}  crc32 {zlib.crc32(files[name]):08x}")
    print(f"Wrote {args.output}")


if __name__ == "__main__":
    main()
