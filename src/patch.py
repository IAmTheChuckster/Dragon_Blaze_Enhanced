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

BUILD = 24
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
               "2fe62fd62fc64f226e43d129410b64e3d128410b64e3d128410b64e3e0760dede0780cedd326d1273e10890073016230622c903b01ee953a2158892960d3c802891760c3c8028b02e201a006000922288903e10c3217890072012320e1fd65d32519e0760e5565c32519e0780e55a01100092228890ce10c3217890960d3cb026503e0760e5565c3e1fd2519e0780e55e2002320d109410b64e3e0760ed5e0780ec54f266cf66df6000b6ef600c002000003252006011f52060120a406012228060ffe0006070ef4",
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
    (0x032520, "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
               "2f464f22d187410b0009d188410b54f14f2664f22f862f962fa62fb6d17ad27b34208900710485112008890570ff811120088b01e0002101e03c014d41158b45e07e004dc8208b41d8716881d97148158b3c78ff6195e25c212f0a1ad16e3a1ce03a01ad21188bf2e04401ad21188beee03c00adc90f8803890188048be78542610385a231088544620385a43208211f031a222f0b1a33bc9ba633b789d7e3096b3b31378b00613331b3890061b332378b00623332b3890062b34128422850a1301c1a0150a2302cafc11a026bf66af669f668f6d151412b64f60037031a62534208d049320c85212008890760212f16917d301061f68902a0017001e00122010307031ae03c81216012330c2132d249420b00092f462f562f66e030054de032064d645365639660d03f400b000966f665f6d23b422b64f661f252f2321c85224f222f862f962fa62fb668036583e04004ee9647d12a410be700d135410b0009d129d22a3e20890071046911e00239038b1fea006293e300e00a32038b0272f6affa73012f267a01623323388bf3d21f3e208b01a00678a4982563a3730178f443108bfcc712b0106403b00964f64a108bfb6bf66af669f668f64f26000b0009e00c240f041ad00d340c4f226583960de700e0022f06d10b410b00097f044f26000b780c012e00da1900038400f87fff0000040010000000000090ad0006a34c0600f91e0600fe22060ffe1006070ef40608284406082644060715580601196406009382000327880003275800032858000328c400031358d1388511c97f62037001c97f63036011c97f3300890a6033811142084200d132312c21416053811160638112000b00094f222f862f962fa62fb62fc62fd62fe6ee06d1286011c97f62038511c97f3200893c60237001c97f210142084200d122312c681569156a11db206bb1dc204b158b2a7bff61c5e254212f0d1ad11d3d1ce04c01dd21188bf285d23088200f011a85d43098200f001a301c30a789e7e04ce1010d1585d2640385d49619bfa86503e0002f0685d2650385d46603d40ed10f410be700afd37f044e108bba6ef66df66cf66bf66af669f668f64f26000b000902400009060ffe20060ff00006070ed406070bd406068dd40009cfa006020988e03c014d41158b26e00531078b026103e03c0415d211d312343089007204e040034e6522d60f6033306c30528b0e2558890c33528b0f356c2252e0053103890a7101e03c0415d108412be472e500356c335289fc2252000b00090009060ffe2806070ef40007a1200602a5b04f22db246a837aa4d2233e2089037b18ea007a4b7a7be04009ee52b139228902e0002b021b02d11e410b00091b9164b265a3750c962ce308d2173e208900e300d118410b000950b42008890670ff1b0454b355b5d111410b00094f26000b000950b2c80189124001c9011b0562b22228890a1b23e1781b14200889004200392ce0400e96e0002b02e0001b02000b0009010c0009060ffe4006070ef4000312b400032924000324fc4f22d404e52c4e0be670d10362104f26000b622c0003126806066788",
     "coin magnet, multiplier, coin counter and payout routines"),
    (0x009AF6, "600d0037001a6312330c",
               "d201422b600d000325fa",
     "kill score: apply the multiplier"),
    (0x010568, "9650e70063f255f2353c85526503e040bd9104ee",
               "d302430b0009a005000900090003265800090009",
     "HUD: draw the coin counter and multiplier with the score"),
    (0x013304, "8b02",
               "0009",
     "keep firing the secondary shot while the dragon is launched"),
    (0x0003F8, "ffffffff",
               "443b1f3d",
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
    (0x0001E8, "ffffffffffffffffffffffffffffffff",
               "400003ed703400edc903203b000b2008",
     "invincibility during bombs: check routine"),
    (0x018080, "903903ed2338",
               "913d410be046",
     "player hit test: call the bomb check"),
    (0x0180FE, "ffff",
               "01e8",
     "player hit test: address of the bomb check"),
    (0x0000E8, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "31b80e16e06502ec4208d041022d42158d01e040e20101de312c000b0d16",
     "tick points routine"),
    (0x0001F8, "ffffffff",
               "060ffe10",
     "tick points: multiplier address"),
    (0x0183EE, "01ee31b8a0150e16",
               "920e420b01eea014",
     "enemy damage: award tick points"),
    (0x01840E, "ffff",
               "00e8",
     "enemy damage: address of the tick points routine"),
    (0x000360, "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
               "d301432b00090009000311c04f22913b301c600d7ff41f02d11c2f12d11c1f1164f365a366b3e700e0022f06d119410b00097f104f26000b7a0b4f2260942008890888208904d105410b0009aff60009aff47a0b4f26000b000900090000036cd1086012cb0121025016cb0111062558890071186012cb022102e04002ee000b32670009060ffe48912f000900000400100000000600fe22",
     "coin pickup stub and the glyph drawer (unused vector table space)"),
    (0x018F2C, "a002e4419c23e440490b0009",
               "a00100099c239324430b0009",
     "coin pickup: call the coin counter"),
    (0x018F7E, "ffff",
               "0360",
     "coin pickup: address of the coin counter"),
    (0x0312B4, "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
               "4f222f56d22160e33028400940092f062f469b3a25588b079b353b08d91dea55d11e410b00099b2f50f13b0862f25af23aacd117e9003215030a4309430160334008303c400032082f267901623322288bf1609330ace10b0017001a4001ea703a0860f6705bd10e410b000949108bf850f220088903d908d108410b00097f0c4f26000b000900be00a8009606070ef4cccccccd000311e8000311ee0000039a0000036ce058024ed109e30760163200890343108bfa000b0009d1046012cb0121025016cb01000b11060009060ffe480003124c",
     "BONUS banner and boss kill detection (unused gap)"),
    (0x03124C, "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
               "000a8500000adccc000b78b0000bd16c000bdef8000c5e18000cc44c323032362d31322d3136204255494c4420323400",
     "boss data records table (unused gap)"),
    (0x0311C0, "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
               "d307d2083e2089007318623232cc2322e2643c208f01e440e441492b00090009060ffe4006070ef4424f4e555300585d00000009",
     "coin pickup counter and banner strings (unused gap)"),
    (0x0324FC, "00000000000000000000000000000000000000000000000000000000",
               "e10ae20a34128b03353c0127affa011ad101412be70000090600f91e",
     "coin number drawer (unused gap)"),
    (0x0166CA, "e04002ee3267",
               "912e410b0009",
     "Technical Bonus award: call the coin payout routine"),
    (0x01672A, "ffff",
               "03c0",
     "Technical Bonus award: address of the coin payout routine"),
    (0x0011F0, "6230622c",
               "430b0009",
     "monitor screen: call the build date and number routine"),
    (0x00127C, "06066788",
               "0003296c",
     "monitor screen: address of the build date and number routine"),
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
