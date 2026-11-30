#!/usr/bin/env python3
"""Convert Beyond Castle Wolfenstein data for the TI-99/4A.

Runs the Rust port's demo to capture its bunker, then writes:
  src/gen/walls.asm    64 wall tile patterns (Option B layout)
  src/gen/bunker.asm   the 64 rooms (16 KB), split over cartridge banks 1-3
  src/gen/bunktab.asm  the bank copy table for the bunker loader
  src/gen/sprites.asm  sprite layers for the player and guard pictures
  src/gen/sym.asm      the original variables (at >2000 + offset) and tables
  src/gen/banks.asm    where each data set starts in the cartridge banks
  build/databanks.bin  cartridge banks 1-31 (data only, 8 KB each)
  src/gen/voices.asm   where each voice is (data/voices/voice0-6.wav)
  src/gen/pictures.asm the title and end pictures' bank, and OPTZBK: the
                       custom bunker data/optionz.dat, if there (menu E)
  build/bunker.bin     the start-up bunker, for tests
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RUST = os.path.join(ROOT, 'ref', 'bcw-rust')   # a copy of the Rust port (src, assets, bin, Cargo files)
GEN = os.path.join(ROOT, 'src', 'gen')
BUILD = os.path.join(ROOT, 'build')

# addresses in the original code segment (see bcw-rust/src/game/sym.rs)
ROOM_INDEX, PLAYER_CELL, V597 = 0x05E2, 0x05E5, 0x0697
GFX_TABLE, GLYPHS = 0x124D, 0x1387 - 0xE0
PIC_PLAYER, PIC_GUARD = 0x1A, 0x1E
CS_SIZE = 0x5B08

# PC colors 1..3 (cyan, magenta, white) -> TI colors (placeholders)
TI_COLOR = {1: 7, 2: 13, 3: 15}


def capture_demo(poll=500):
    """Dump the game state of the Rust port's demo at a keyboard poll."""
    dump = os.path.join(BUILD, 'demo_dump_%d.bin' % poll)
    if not os.path.exists(dump):
        os.makedirs(BUILD, exist_ok=True)
        exe = os.path.join(RUST, 'bin', 'linux-x86_64', 'bcw')
        script = os.path.join(BUILD, 'nokeys.txt')
        open(script, 'w').close()
        subprocess.run([exe, '--test-script', script, '--log', os.path.join(BUILD, 'demo_log.txt'),
                        '--dir', BUILD, '--max-polls', str(poll), '--dump-at', str(poll),
                        '--dump', dump, '--quiet'], check=True, capture_output=True)
    return open(dump, 'rb').read()


# ---------------------------------------------------------------- walls

def brick(col, line):
    """Original brick pattern: lines 0 and 4 gap at x%8 in 1,2, lines 2 and 6 at 5,6."""
    gaps = (1, 2) if line % 4 == 0 else (5, 6)
    return col not in gaps


def wall_pattern(t, hi, hs, vf, v3):
    interior = {0: range(2, 8), 1: range(8), 2: range(8), 3: range(0, 6)}[t]
    stripe = {0: (0, 1), 3: (6, 7)}.get(t, ())
    if t in (1, 2):
        vf = v3 = 0
        hs = hi
    rows = [0] * 8
    def setpix(line, cols):
        for c in cols:
            if brick(c, line):
                rows[line] |= 0x80 >> c
    for line in (0, 2):
        if hi:
            setpix(line, interior)
        if hs:
            setpix(line, stripe)
    if vf:
        for line in (0, 2, 4, 6):
            setpix(line, stripe)
    if v3:
        for line in (0, 2):
            setpix(line, stripe)
    return rows


def wall_patterns():
    pats = []
    for idx in range(64):
        t, bits = idx >> 4, idx & 15
        pats.append(wall_pattern(t, bits & 1, (bits >> 1) & 1, (bits >> 2) & 1, (bits >> 3) & 1))
    return pats


def name_table(cells):
    """Reference for the name table the cartridge builds (one byte per tile)."""
    def cell(r, c):
        return cells[r * 8 + c] if 0 <= r <= 8 and 0 <= c <= 7 else 0
    def hw(r, c):
        return 1 if (cell(r, c) & 4) or (cell(r - 1, c) & 8) else 0
    def vw(r, b):
        return 1 if (cell(r, b) & 1) or (cell(r, b - 1) & 2) else 0
    nt = []
    for ty in range(24):
        for tx in range(32):
            q = ty - 1
            if q < 0 or q > 18:
                nt.append(0)
                continue
            r, boundary = q >> 1, (q & 1) == 0
            k, t = tx >> 2, tx & 3
            idx = t * 16
            if boundary:
                hi = hw(r, k)
                idx += hi
                if t in (1, 2):
                    nt.append(idx + 2 * hi)
                    continue
                nb = k - 1 if t == 0 else k + 1
                idx += 2 * (1 if hi or hw(r, nb) else 0)
            if t in (0, 3):
                b = k if t == 0 else k + 1
                if r <= 8:
                    idx += 4 * vw(r, b)
                if boundary:
                    idx += 8 * vw(r - 1, b)
            nt.append(idx)
    return nt


# ---------------------------------------------------------------- characters

def picture(cs, n, cols=3, rows=3):
    """Render picture n (a glyph list) to a grid of PC colors 0..3, 8 pixels
    a glyph (24x24 for the characters)."""
    w = lambda o: cs[o] | (cs[o + 1] << 8)
    p = w(GFX_TABLE + n)
    grid = [[0] * (8 * cols) for _ in range(8 * rows)]
    gx = gy = 0
    while cs[p]:
        g = cs[p]
        p += 1
        if g == 0x0D:
            gx, gy = 0, gy + 1
            continue
        for row in range(8):
            v = w(GLYPHS + g * 16 + row * 2)
            b = (v & 0xFF, v >> 8)
            for x in range(8):
                c = (b[x // 4] >> (6 - 2 * (x % 4))) & 3
                if gy < rows and gx < cols:
                    grid[gy * 8 + row][gx * 8 + x] = c
        gx += 1
    return grid


def sprite_layers(grid):
    """Split a picture into one-color 16x16 sprites: (dx, dy, color, 32-byte pattern)."""
    layers = []
    for pc in (1, 3, 2):
        todo = {(x, y) for y in range(len(grid)) for x in range(len(grid[0])) if grid[y][x] == pc}
        while todo:
            y0 = min(y for x, y in todo)
            band = [(x, y) for x, y in todo if y0 <= y < y0 + 16]
            x0 = min(x for x, y in band)
            box = {(x, y) for x, y in band if x0 <= x < x0 + 16}
            pat = [0] * 32
            for x, y in box:
                dx, dy = x - x0, y - y0
                pat[(16 if dx >= 8 else 0) + dy] |= 0x80 >> (dx & 7)
            layers.append((x0, y0, TI_COLOR[pc], pat))
            todo -= box
    return layers


def char_layers(grid):
    """Character sprites, one color each, with the bands placed so that
    as few sprites as possible share a scan line (the TI shows 4 a line):
    each color gets one 16-line band, or two when it spans more lines;
    the band rows are searched for the lowest count on the busiest line,
    then the fewest sprites. Falls back to sprite_layers when a band
    would be wider than 16 pixels."""
    import itertools
    rows = {}
    for y, row in enumerate(grid):
        for x, v in enumerate(row):
            if v:
                rows.setdefault(v, set()).add(y)
    opts = []
    for col in (1, 3, 2):
        if col not in rows:
            continue
        r = sorted(rows[col])
        lo, hi = r[0], r[-1]
        cands = []
        if hi - lo < 16:
            cands = [(y0,) for y0 in range(max(0, hi - 15), lo + 1)]
        else:
            for y0 in range(lo - 8, lo + 1):
                for y1 in range(max(y0 + 1, hi - 15), hi + 1):
                    cov = set(range(y0, y0 + 16)) | set(range(y1, y1 + 16))
                    if all(y in cov for y in r):
                        cands.append((y0, y1))
        opts.append([(col, ys) for ys in cands])
    best = None
    for combo in itertools.product(*opts):
        cnt = [0] * 64
        for _, ys in combo:
            for y0 in ys:
                for y in range(y0, y0 + 16):
                    cnt[y + 16] += 1
        key = (max(cnt), sum(len(ys) for _, ys in combo))
        if best is None or key < best[0]:
            best = (key, combo)
    layers = []
    for col, ys in best[1]:
        todo = {(x, y) for y in range(len(grid)) for x in range(len(grid[0])) if grid[y][x] == col}
        for y0 in ys:
            box = {(x, y) for x, y in todo if y0 <= y < y0 + 16}
            if not box:
                continue
            x0 = min(x for x, y in box)
            if max(x for x, y in box) - x0 >= 16:
                return sprite_layers(grid)
            pat = [0] * 32
            for x, y in box:
                dx, dy = x - x0, y - y0
                pat[(16 if dx >= 8 else 0) + dy] |= 0x80 >> (dx & 7)
            layers.append((x0, y0, TI_COLOR[col], pat))
            todo -= box
    return layers


def bitmap_picture(v):
    """A PC CGA screen (320x200, 4 colors) as a TI bitmap screen: the
    pixels 1:1 (not scaled, so lines stay sharp), the 256 columns in the
    middle of the drawing (its sides trimmed evenly; Greg, Nov 2026), rows
    0-191; each 8-pixel row takes the two most used colors, the others
    going to the nearer one. Returns 6144 pattern bytes and 6144 color
    bytes."""
    rgb = {0: (0, 0, 0), 1: (85, 255, 255), 2: (255, 85, 255), 3: (255, 255, 255)}
    img = [[0] * 320 for _ in range(200)]
    for y in range(200):
        base = (y & 1) * 0x2000 + (y >> 1) * 80
        for xb in range(80):
            b = v[base + xb]
            for k in range(4):
                img[y][xb * 4 + k] = (b >> (6 - 2 * k)) & 3
    used = [x for x in range(320) if any(img[y][x] for y in range(200))] or [32]
    x0 = max(0, min(64, (used[0] + used[-1] + 1 - 256) // 2))
    pat, col = bytearray(6144), bytearray(6144)
    for ty in range(24):
        for tx in range(32):
            for r in range(8):
                y = ty * 8 + r
                row = [img[y][x0 + tx * 8 + i] for i in range(8)]
                cnt = {}
                for p in row:
                    cnt[p] = cnt.get(p, 0) + 1
                order = sorted(cnt, key=lambda p: (-cnt[p], p))
                a = order[0]
                b = order[1] if len(order) > 1 else (0 if a else 3)
                fg, bg = (a, b) if a != 0 else (b, a)   # black stays the background
                def near(p):
                    da = sum((x - y) ** 2 for x, y in zip(rgb[p], rgb[fg]))
                    db = sum((x - y) ** 2 for x, y in zip(rgb[p], rgb[bg]))
                    return da <= db
                bits = 0
                for i, p in enumerate(row):
                    if p == fg or (p != bg and near(p)):
                        bits |= 0x80 >> i
                o = (ty * 32 + tx) * 8 + r
                pat[o] = bits
                col[o] = (TI_COLOR.get(fg, 1) << 4) | TI_COLOR.get(bg, 1)
    return pat, col


TI_RGB = [(0, 0, 0), (0, 0, 0), (33, 200, 66), (94, 220, 120),
          (84, 85, 237), (125, 118, 252), (212, 82, 77), (66, 235, 245),
          (252, 85, 84), (255, 121, 120), (212, 193, 84), (230, 206, 128),
          (33, 176, 59), (201, 91, 186), (204, 204, 204), (255, 255, 255)]


def write_png_picture(path, pat, col):
    """A bitmap picture as a 256 x 192 PNG in the TI's colors."""
    from PIL import Image
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im = Image.new('RGB', (256, 192))
    px = im.load()
    for y in range(192):
        for x in range(256):
            o = ((y // 8) * 32 + x // 8) * 8 + y % 8
            c = col[o] >> 4 if (pat[o] >> (7 - x % 8)) & 1 else col[o] & 15
            px[x, y] = TI_RGB[c]
    im.save(path)


def png_picture(path):
    """A 256 x 192 picture as a TI bitmap screen: each pixel takes the
    nearest TI color, and each 8-pixel row its two most used colors (the
    others go to the nearer of the two)."""
    from PIL import Image
    im = Image.open(path).convert('RGB').resize((256, 192))
    px = im.load()
    def nearest(rgb, cands):
        return min(cands, key=lambda c: sum((a - b) ** 2 for a, b in zip(rgb, TI_RGB[c])))
    pat, col = bytearray(6144), bytearray(6144)
    for ty in range(24):
        for tx in range(32):
            for r in range(8):
                row = [nearest(px[tx * 8 + i, ty * 8 + r], range(1, 16)) for i in range(8)]
                cnt = {}
                for p in row:
                    cnt[p] = cnt.get(p, 0) + 1
                order = sorted(cnt, key=lambda p: (-cnt[p], p))
                a = order[0]
                b = order[1] if len(order) > 1 else (1 if a != 1 else 15)
                fg, bg = (a, b) if a != 1 else (b, a)        # black stays the background
                bits = 0
                for i, p in enumerate(row):
                    if nearest(TI_RGB[p], (fg, bg)) == fg:
                        bits |= 0x80 >> i
                o = (ty * 32 + tx) * 8 + r
                pat[o], col[o] = bits, (fg << 4) | bg
    return pat, col


def guard_pants(grid):
    """Guard pants (picture rows 16-18) are magenta instead of cyan, so that
    a guard fits in 4 one-color sprites (Priglmeier, Nov 2026)."""
    for y in (16, 17, 18):
        grid[y] = [2 if c == 1 else c for c in grid[y]]
    return grid


def decode_cell(c):
    return c >> 3, c & 7  # row, column


# ---------------------------------------------------------------- output

def asm_bytes(label, data, per=8):
    out = [label]
    for i in range(0, len(data), per):
        out.append('       BYTE ' + ','.join('>%02X' % b for b in data[i:i + per]))
    return '\n'.join(out) + '\n'


CS_RAM = 0x2000      # the first 8 KB of the original code segment live in RAM at >2000
TOTAL_BANKS = 64      # 512 KB (Greg, Nov 2026: room for the title and end pictures)
VOICE_RATE = 6000   # samples per second for the voices
VOICE_DELAY = 20    # the player's delay loop count for that rate (tune by ear)


def voice_samples():
    """data/voices/voice0.wav ... voice6.wav (any format ffmpeg reads; else
    the PC version's sample from the Rust port) as
    4-bit attenuation values for the sound chip, two per byte; [] if missing.
    The level of each sample (0-255, silence 128) becomes the chip volume
    nearest to it (2 dB steps), the loudest sample at full level. Quiet
    ends are trimmed; at most 8 KB."""
    import math
    d = os.environ.get('BCW_VOICES', os.path.join(ROOT, 'data', 'voices'))
    # without a recording: the PC version's Sound Blaster sample, as the
    # Rust port plays it (voices 0-4 in sb1.bin, 5-6 in sb2.bin, offsets
    # and lengths from the code segment's sbVoiceTable, 22222 Hz)
    code = open(os.path.join(RUST, 'assets', 'code.bin'), 'rb').read()
    offs = [code[0x50F9 + 2 * v] | code[0x50FA + 2 * v] << 8 for v in range(7)]
    lens = [code[0x5107 + 2 * v] | code[0x5108 + 2 * v] << 8 for v in range(7)]
    sb = [open(os.path.join(RUST, 'assets', 'sb%d.bin' % n), 'rb').read() for n in (1, 2)]
    out = []
    for v in range(7):
        f = os.path.join(d, 'voice%d.wav' % v)
        if os.path.exists(f):
            src = ['-i', f]
            raw = None
        else:
            raw = sb[0 if v <= 4 else 1][offs[v]:offs[v] + lens[v]]
            src = ['-f', 'u8', '-ar', '22222', '-ac', '1', '-i', '-']
        pcm = subprocess.run(['ffmpeg', '-v', 'error'] + src + ['-ac', '1', '-ar', str(VOICE_RATE),
                              '-f', 'u8', '-'], input=raw, capture_output=True, check=True).stdout
        loud = [i for i, s in enumerate(pcm) if abs(s - 128) > 6]
        pcm = pcm[loud[0]:loud[-1] + 1] if loud else b''
        peak = max([abs(s - 128) for s in pcm] or [1])     # as loud as the chip goes
        pcm = bytes(max(0, min(255, 128 + (s - 128) * 127 // peak)) for s in pcm)
        def att(s):
            if s == 0:
                return 15
            return min(15, int(round(-20 * math.log10(s / 255.0) / 2)))
        nib = [att(s) for s in pcm]
        if len(nib) % 2:
            nib.append(nib[-1])
        smp = bytes((nib[i] << 4) | nib[i + 1] for i in range(0, len(nib), 2))
        out.append(smp[:0x2000])
    return out
CODE_BANKS = 6      # banks 0-5 hold the program; data starts after them

# read-only tables above the RAM window, copied into bank 0: (name, offset, length)
ROM_TABLES = [('T_SKILL', 0x390A, 0x1E),   # V3536, V353B, V3545, V3549, V354E
              ('C_V4798', 0x4E56, 3),
              ('C_V448B', 0x4B01, 32),  # guards: direction lists
              ('C_V3827', 0x3CD3, 4), ('C_V382B', 0x3CD7, 4),   # SS men: entry edges
              ('C_V382F', 0x3CDB, 4), ('C_V3833', 0x3CDF, 4),
              ('C_V3861', 0x3D0D, 6), ('C_V3867', 0x3D13, 6),   # guards: by skill level
              ('C_V4750', 0x4E0C, 19), ('C_V479B', 0x4E59, 32),  # voices: delays, messages
              ('C_V4487', 0x4AFD, 2), ('C_V4489', 0x4AFF, 2),    # health levels
              ('C_V386C', 0x3D18, 6), ('C_V381F', 0x3CCB, 8),    # bribes, pass bits
              ('C_V3857', 0x3D04, 6), ('C_V385C', 0x3D09, 6),    # guard wait times by skill
              ('C_V439E', 0x49F0, 6), ('C_V44E9', 0x4B69, 16),   # guard aim by skill, guard pictures
              ('C_V383B', 0x3CE7, 16), ('C_V46DA', 0x4D92, 16),  # a new guard, secret messages
              ('C_V1DA9', 0x203B, 14), ('C_V1E7A', 0x213D, 14),  # bumping into, per-turn object tables
              ('C_V2CFC', 0x3018, 32), ('C_V2C84', 0x2F91, 8),   # closet contents, dropping an item
              ('C_V2CEC', 0x3008, 16), ('C_V2C8C', 0x2F99, 4),   # action times, items by slot
              ('C_V35EF', 0x3A56, 8)]                            # menu selection boxes


def rand_table():
    """The Rust port's stand-in for the PC ROM at F800:0000 (bios.rs rom_f800)."""
    rom = bytearray(0x10000)
    x = 0x1F2E3D4C
    for i in range(0x10000):
        x ^= (x << 13) & 0xFFFFFFFF
        x ^= x >> 17
        x ^= (x << 5) & 0xFFFFFFFF
        rom[i] = (x >> 11) & 0xFF
    font = open(os.path.join(RUST, 'assets', 'font8x8.bin'), 'rb').read()
    rom[0x7A6E:0x7A6E + 1024] = font
    rom[0x7F53] = 0xCF
    rom[0x7FFE] = 0xFC
    return bytes(rom)


HIGH_RAM = 0xB000    # variables above the first 8 KB, packed here


def sym_table():
    import re
    sym = {}
    for line in open(os.path.join(RUST, 'src', 'game', 'sym.rs')):
        m = re.match(r'pub const (\w+): u16 = 0x([0-9A-Fa-f]+);', line)
        if m:
            sym[m.group(1)] = int(m.group(2), 16)
    return sym


def written_high(sym):
    """Code-segment offsets >= 2000h that the game writes, as clusters."""
    import glob, re
    src = ''.join(open(f).read() for f in glob.glob(os.path.join(RUST, 'src', 'game', '*.rs')))
    offs = set()
    for m in re.finditer(r'self\.(setb|setw|incb|decb)\(\s*([A-Z_0-9]+)', src):
        off = sym.get(m.group(2))
        if off is not None and off >= CS_RAM:
            offs.update((off, off + 1) if m.group(1) == 'setw' else (off,))
    for m in re.finditer(r'self\.(setb|setw)\(\s*([A-Z_0-9]+)\s*\+', src):
        off = sym.get(m.group(2))
        if off is not None and off >= CS_RAM:
            offs.update(range(off, off + 0x20))   # indexed tables: the queue at V4764 has 32 bytes
    clusters = []
    for off in sorted(offs):
        if clusters and off - clusters[-1][1] <= 8:
            clusters[-1][1] = off + 1
        else:
            clusters.append([off, off + 1])
    out, ti = [], HIGH_RAM
    for a, b in clusters:
        out.append((a, b - a, ti))
        ti += b - a + (b - a) % 2
    return out


def memory_map():
    """(code-segment offset, length, TI address) for every RAM-resident part."""
    sym = sym_table()
    return [(0, CS_RAM, 0x2000)] + written_high(sym)


def symbols():
    sym = sym_table()
    high = written_high(sym)
    out = []
    for name, off in sorted(sym.items(), key=lambda kv: kv[1]):
        if off < CS_RAM:
            out.append('C_%-14s EQU >%04X' % (name, 0x2000 + off))
            continue
        for a, n, ti in high:
            if a <= off < a + n:
                out.append('C_%-14s EQU >%04X   original %04X' % (name, ti + off - a, off))
                break
    return out


def layer_table(label, layers, first_pattern):
    out = [label, '       DATA %d' % len(layers)]
    for i, (dx, dy, color, pat) in enumerate(layers):
        out.append('       BYTE %d,%d,%d,%d' % (dx, dy, (first_pattern + i) * 4, color))
    return '\n'.join(out) + '\n'


def main():
    d = capture_demo()
    cs = d[:CS_SIZE]
    os.makedirs(GEN, exist_ok=True)
    code = open(os.path.join(RUST, 'assets', 'code.bin'), 'rb').read()
    data = open(os.path.join(RUST, 'assets', 'data.bin'), 'rb').read()
    opta = open(os.path.join(ROOT, 'data', 'optiona.dat'), 'rb').read()
    optc = open(os.path.join(ROOT, 'data', 'optionc.dat'), 'rb').read()

    # data sets, each starting on a bank boundary
    sets = [('RNDBK', rand_table()), ('DSBK', data[:0x7000]), ('OPTABK', opta),
            ('OPTCBK', optc), ('CSBK', code[:CS_SIZE])]
    banks, starts = [], {}
    for name, blob in sets:
        starts[name] = CODE_BANKS + len(banks)
        for i in range(0, len(blob), 0x2000):
            banks.append(bytes(blob[i:i + 0x2000]).ljust(0x2000, b'\0'))
    # the guards' voices (data/voices/voice0-6.wav, if there): 4-bit
    # samples for the TI sound chip, each voice inside one bank, banks up
    # before the last (the last keeps a copy of bank 0 for start-up)
    voices = voice_samples()
    voxtab = [(0, 0, 0)] * 7
    vbank = None
    for v, smp in enumerate(voices):
        if not smp:
            continue
        if vbank is None or vused + len(smp) > 0x2000:
            if CODE_BANKS + len(banks) > TOTAL_BANKS - 2:
                print('voice %d: no bank left, left out' % v)
                continue
            banks.append(bytes(0x2000))
            vbank, vused = len(banks) - 1, 0
        banks[vbank] = banks[vbank][:vused] + smp + banks[vbank][vused + len(smp):]
        voxtab[v] = (0x6000 + 2 * (CODE_BANKS + vbank), 0x6000 + vused, len(smp))
        vused += len(smp)
    with open(os.path.join(GEN, 'voices.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: the voices (bank select, address, bytes)\n')
        for i, (b, a, n) in enumerate(voxtab):
            f.write('%-6s DATA >%04X,>%04X,%d\n' % ('VOXTAB' if i == 0 else '', b, a, n))
        f.write('VOXDLY EQU  %d                 delay per sample (about %d Hz)\n' % (VOICE_DELAY, VOICE_RATE))
    vlist = ', '.join('%d=%d bytes' % (v, t[2]) for v, t in enumerate(voxtab) if t[2])
    print('voices: %s' % (vlist or 'none (no data/voices/voice0-6.wav)'))
    with open(os.path.join(GEN, 'banks.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: first bank of each data set (bank select address)\n')
        for name, _ in sets:
            f.write('%-6s EQU >%04X            bank %d\n' % (name, 0x6000 + 2 * starts[name], starts[name]))
    # the start-up bunker: the data segment's 900h buffer, as the demo starts it
    bunker = data[0x3000:0x7000]
    open(os.path.join(BUILD, 'bunker.bin'), 'wb').write(bunker)

    with open(os.path.join(GEN, 'sym.asm'), 'w') as f:
        f.write('* generated by tools/convert.py from bcw-rust/src/game/sym.rs:\n')
        f.write('* the original variables, at >2000 + their code-segment offset\n')
        f.write('\n'.join(symbols()) + '\n')
    import json
    mm = memory_map()
    json.dump(mm, open(os.path.join(BUILD, 'memmap.json'), 'w'))
    with open(os.path.join(GEN, 'clusters.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: variables above the first 8 KB\n')
        f.write('* (TI address, code-segment offset, length), copied at start-up\n')
        f.write('CLUSTB\n')
        for off, n, ti in mm[1:]:
            f.write('       DATA >%04X,>%04X,%d\n' % (ti, off, n))
        f.write('       DATA 0\n')
    # bank 2: the messages and the decimal table (text output lives there)
    with open(os.path.join(GEN, 'tables2.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: messages (original 235D-2D9C), decimal table\n')
        msgs = code[0x235D:0x2D9D]
        # the TI key is ENTER (same length, so the message table keeps its layout)
        assert msgs.count(b'Press return to begin...') == 1
        msgs = msgs.replace(b'Press return to begin...', b'Press ENTER to begin... ')
        f.write(asm_bytes('C_MESSAGES', msgs, 16))
        f.write(asm_bytes('C_DEC_LOOKUP', code[0x22B9:0x22C3]))
        f.write('       EVEN\n')
    # the PC's 8x8 font, characters 32-127, as TI patterns 64-159
    font = open(os.path.join(RUST, 'assets', 'font8x8.bin'), 'rb').read()
    with open(os.path.join(GEN, 'font.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: 8x8 font, characters 32-127\n')
        f.write(asm_bytes('FONTPT', font[32 * 8:128 * 8]))
    with open(os.path.join(GEN, 'tables.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: read-only tables from the code segment\n')
        for name, off, n in ROM_TABLES:
            f.write(asm_bytes(name, code[off:off + n]))
        f.write('       EVEN\n')
        # where each speaker voice ends (its FFh byte) in the data segment:
        # the TI does not walk the 1-bit voice data, but keeps the pointer
        ends = []
        for v in range(16):
            p = code[0x5192 + 2 * v] | (code[0x5193 + 2 * v] << 8)
            for _ in range(0x8000):
                p = (p + 1) & 0xFFFF
                if p >= len(data) or data[p] == 0xFF:
                    break
            ends.append(p)
        f.write('* where speaker voices 0-15 end (original data-segment offsets)\n')
        f.write('VEND   DATA ' + ','.join('>%04X' % e for e in ends[:8]) + '\n')
        f.write('       DATA ' + ','.join('>%04X' % e for e in ends[8:]) + '\n')

    pats = wall_patterns()
    with open(os.path.join(GEN, 'walls.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: 64 wall tile patterns\n')
        f.write(asm_bytes('WALLPT', [b for p in pats for b in p]))

    # Character pictures as the PC draws them: the player's head, body and
    # legs follow the way he walks (sub_27: v10b0, v10b4, v10b8 from v721,
    # v716), his gun glyphs the way it points (v10b3, v10b5 from v6df,
    # v6ea; gunDir 0 = holstered). A guard's head, body and legs follow
    # its direction (loc_452: v10a3, v10a7, v10ab from v44e9, v70b), its
    # gun glyphs its gun direction (v10a6, v10a8). Each distinct picture is
    # a variant of up to 6 one-color sprites, kept in the sprite banks and
    # copied into the character's 6 sprite patterns when it changes.
    dirs = [0, 1, 2, 4, 5, 6, 8, 9, 10]
    variants, index = [], {}
    def variant(grid):
        lay = char_layers(grid)
        if len(lay) > 6:
            raise SystemExit('a character needs %d sprites: %s' % (len(lay), [(x, y, col) for x, y, col, _ in lay]))
        key = tuple((x, y, col, tuple(pt)) for x, y, col, pt in lay)
        if key not in index:
            index[key] = len(variants)
            variants.append(lay)
        return index[key]
    plyv, grdv = [], []
    for d in range(11):
        dd = d if d in dirs else 0
        for gd in range(11):
            c2 = bytearray(cs)
            c2[0x1293], c2[0x1297], c2[0x129B] = cs[0x0821 + dd], 0x75 if dd == 2 else 0x77, cs[0x0816 + dd]
            c2[0x1296], c2[0x1298] = cs[0x07DF + gd], cs[0x07EA + gd]
            plyv.append(variant(picture(bytes(c2), PIC_PLAYER)))
    # with the dagger in hand (v4d9 set), the arm glyphs come from v6f5 and
    # v700 instead (loc_110): PLYV entries 121-241
    for d in range(11):
        dd = d if d in dirs else 0
        for gd in range(11):
            c2 = bytearray(cs)
            c2[0x1293], c2[0x1297], c2[0x129B] = cs[0x0821 + dd], 0x75 if dd == 2 else 0x77, cs[0x0816 + dd]
            c2[0x1296], c2[0x1298] = cs[0x07F5 + gd], cs[0x0800 + gd]
            plyv.append(variant(picture(bytes(c2), PIC_PLAYER)))
    def guard(head, dd, gd):
        c2 = bytearray(cs)
        c2[0x1285], c2[0x1287] = 0x20, 0x20
        c2[0x1286], c2[0x128A], c2[0x128E] = head, 0x75 if dd == 2 else 0x77, cs[0x080B + dd]
        c2[0x1289], c2[0x128B] = cs[0x07DF + gd], cs[0x07EA + gd]
        # pants cyan as on the PC, gun and feet white: two colors, so a
        # guard needs 2 sprites a scan line (Greg, Nov 2026)
        g = picture(bytes(c2), PIC_GUARD)
        return variant([[3 if v == 2 else v for v in row] for row in g])
    for d in range(11):
        dd = d if d in dirs else 0
        for gd in range(11):
            grdv.append(guard(cs[0x4B69 + dd], dd, gd))
    fuehrer = guard(0x4B, 0, 0)          # room 3Ch, slot 80h: the Fuehrer himself
    # the variants: 212 bytes each (count, 6 x dx dy color, 1 spare, 6 x 32 pattern
    # bytes), 46 a bank, in the banks after the voices
    per = 0x2000 // 212
    sbank = CODE_BANKS + len(banks)
    for i, lay in enumerate(variants):
        if i % per == 0:
            assert CODE_BANKS + len(banks) <= TOTAL_BANKS - 2, 'no bank left for the sprites'
            banks.append(bytearray(0x2000))
        rec = bytearray(212)
        rec[0] = len(lay)
        for k, (dx, dy, col, pat) in enumerate(lay):
            rec[1 + 3 * k:4 + 3 * k] = bytes((dx, dy & 0xFF, col))   # dy may be negative
            rec[20 + 32 * k:52 + 32 * k] = bytes(pat)
        banks[-1][(i % per) * 212:(i % per) * 212 + 212] = rec
    for i in range(sbank - CODE_BANKS, len(banks)):
        banks[i] = bytes(banks[i])
    # closets and the alarm box: tiles where the PC draws them (the top of
    # the cell, 4 pixels in, so 4 pixels off the tile grid): a closet
    # (loc_124: picture 0 open, 2 shut), the alarm box (some_proc3: glyph
    # 7Eh, 7Fh while it rings). Each stamp: its tiles (column, row from
    # the cell's tile column 4c and row 2r+1), each with 8 pattern bytes
    # and 8 colors (object color in the high nibble, 0 = row left alone).
    def glyph_grid(g):
        w = lambda o: cs[o] | (cs[o + 1] << 8)
        grid = [[0] * 8 for _ in range(8)]
        for row in range(8):
            v = w(GLYPHS + g * 16 + row * 2)
            b = (v & 0xFF, v >> 8)
            for x in range(8):
                grid[row][x] = (b[x // 4] >> (6 - 2 * (x % 4))) & 3
        return grid
    def stamp(grid):
        h, w = len(grid), len(grid[0])
        tiles = []
        for ty in range((h + 7) // 8):
            for tx in range((w + 4 + 7) // 8):
                pat, col = [], []
                for row in range(8):
                    bits, count = 0, {}
                    for px in range(8):
                        x, y = tx * 8 + px - 4, ty * 8 + row
                        if 0 <= x < w and y < h and grid[y][x]:
                            bits |= 0x80 >> px
                            count[grid[y][x]] = count.get(grid[y][x], 0) + 1
                    pat.append(bits)
                    col.append(TI_COLOR[max(count, key=lambda k: (count[k], k == 1))] << 4 if count else 0)
                if any(pat):
                    tiles.append((tx, ty, pat, col))
        return tiles
    def bar_grid(n):
        g = glyph_grid(0x76)
        return [row * n for row in g]
    def moved(tiles, dx, dy):
        return [(tx + dx, ty + dy, p, col) for tx, ty, p, col in tiles]
    # every object the PC draws, its tiles placed from the cell's tile
    # column 4c and tile row 2r (see design.md, Objects)
    stamps = [('STCL0', moved(stamp(picture(cs, 0, 3, 4)), 0, 1)),     # closet open
              ('STCL1', moved(stamp(picture(cs, 2, 3, 4)), 0, 1)),     # closet shut
              ('STAL0', moved(stamp(glyph_grid(0x7E)), 0, 1)),        # alarm box
              ('STAL1', moved(stamp(glyph_grid(0x7F)), 0, 1)),        # ringing
              ('STBODY', moved(stamp(picture(cs, 0x0A, 3, 1)), 0, 2)),  # a body
              ('STBOMB', moved(stamp(glyph_grid(0x46)), 0, 4)),       # the placed bomb
              ('STDOOR', moved(stamp(glyph_grid(0x55)), 0, 1)),       # the exit door
              ('STSGUP', moved(stamp(glyph_grid(0x6A)), 0, 1)),       # its sign: up,
              ('STSGDN', moved(stamp(glyph_grid(0x7B)), 0, 1))]       # down (sub_19)
    for k in range(7):                                                # desks, tables
        w = 20 if k >= 5 else 4
        stamps.append(('STDSK%d' % k, moved(stamp(picture(cs, 0x0C + 2 * k, w, 3)), -1, 2)))
    for n in range(1, 8):                                             # the door's bars
        stamps.append(('STBAR%d' % n, moved(stamp(bar_grid(n)), 0, 5)))
    # the bulletproof door, object type 60h (vd0b: picture 8, glyphs 6Eh,
    # 70h, 70h, 70h, at the top of the cell like a closet)
    stamps.append(('STBPD', moved(stamp(picture(cs, 8, 1, 4)), 0, 1)))
    # into their own bank: count, the tiles' columns and rows (least and
    # most: which stamps can share a tile), then per tile column, row,
    # its picture's number (the same pixels and colors, the same number:
    # tiles that look alike share a pattern, stamps.asm), 0, 8 pattern
    # bytes, 8 colors (20 bytes)
    assert CODE_BANKS + len(banks) <= TOTAL_BANKS - 2, 'no bank left for the stamps'
    stbank = CODE_BANKS + len(banks)
    blob, addr, tid = bytearray(), {}, {}
    for name, tiles in stamps:
        addr[name] = 0x6000 + len(blob)
        blob += bytes((len(tiles) >> 8, len(tiles) & 0xFF))
        xs, ys = [t[0] for t in tiles], [t[1] for t in tiles]
        blob += bytes((min(xs) & 0xFF, max(xs) & 0xFF, min(ys), max(ys)))
        for tx, ty, pat, col in tiles:
            key = bytes(pat) + bytes(col)
            tid.setdefault(key, len(tid))
            blob += bytes((tx & 0xFF, ty, tid[key], 0)) + bytes(pat) + bytes(col)
    assert len(tid) <= 255, 'stamps: %d different tiles' % len(tid)
    assert len(blob) <= 0x2000, 'stamps: %d bytes' % len(blob)
    banks.append(bytes(blob).ljust(0x2000, b'\0'))
    with open(os.path.join(GEN, 'stamps.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: object stamps (bank %d, %d bytes)\n' % (stbank, len(blob)))
        f.write('STMBK  EQU >%04X\n' % (0x6000 + 2 * stbank))
        for name, _ in stamps:
            f.write('%-6s EQU >%04X\n' % (name, addr[name]))
        f.write('STDSKT DATA %s\n' % ','.join('STDSK%d' % k for k in range(7)))
        f.write('STBART DATA %s\n' % ','.join('STBAR%d' % n for n in range(1, 8)))
    with open(os.path.join(GEN, 'sprites.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: character pictures\n')
        f.write('SPRBK0 EQU >%04X            the first sprite bank (bank %d)\n' % (0x6000 + 2 * sbank, sbank))
        f.write('SPRPER EQU %d               variants a bank, 212 bytes each\n' % per)
        f.write('FUEHV  EQU %d\n' % fuehrer)
        f.write('* variant for the player: MOVE_DIR * 11 + GUN_DIR (+ 121 with the dagger)\n')
        f.write(asm_bytes('PLYV', plyv, 11))
        f.write('* variant for a guard: its direction * 11 + its gun direction\n')
        f.write(asm_bytes('GRDV', grdv, 11))
        f.write('       EVEN\n')
    allp = [t for _, tiles in stamps for t in tiles]
    # the gunshot "bang" (glyph 71h, drawn by fire_gun and the guards
    # where the gun points): two 16x16 sprite patterns, cyan (and white)
    # and magenta
    bang = glyph_grid(0x71)
    with open(os.path.join(GEN, 'sprites.asm'), 'a') as f:
        pats = []
        for want in ((1, 3), (2,)):
            p = [0] * 32
            for y in range(8):
                for x in range(8):
                    if bang[y][x] in want:
                        p[y] |= 0x80 >> x
            pats += p
        f.write('* the gunshot bang (glyph 71h): cyan and white, magenta\n')
        f.write(asm_bytes('FLASHP', pats))
        # the pass or money shown by the player when he hands it over
        # (bribe_guard, loc_529): glyph 14h-18h (passes 1-5) or 24h ('$'),
        # then glyph 13h, one white sprite each (patterns SPRDYN+2 on),
        # and a black block behind them (SPRDYN+8) so the number reads
        bad = []
        for g in (0x14, 0x15, 0x16, 0x17, 0x18, 0x24):
            # the number or '$' 4 pixels further right, centered in the
            # box, and 1 pixel lower (Greg, Nov 2026)
            shift, down = 4, 1
            row = [[1] * 16 for _ in range(8)]
            gg = glyph_grid(g)
            for y in range(8 - down):
                for x in range(8):
                    if gg[y][x] != 3:              # the sign's own pixels show black
                        row[y + down][x + shift] = 0
            p = [0] * 32
            for y in range(8):
                for x in range(16):
                    if row[y][x]:
                        p[(16 if x >= 8 else 0) + y] |= 0x80 >> (x & 7)
            bad += p
        bad += [0xFF] * 8 + [0] * 8 + [0xFF] * 8 + [0] * 8   # a black 16x8 block behind
        f.write('* the passes 1-5 and the money as the player hands them over\n')
        f.write(asm_bytes('BADGP', bad))
    print('%d data banks (%s), %d character pictures in banks %d-%d, %d object stamp tiles in bank %d' % (
        len(banks), ', '.join('%s=%d' % (n, starts[n]) for n, _ in sets), len(variants),
        sbank, stbank - 1, len(allp), stbank))
    # the title and end pictures (the PC's, from the Rust port's
    # logo.bin), as TI bitmap screens: per picture a bank of patterns and
    # a bank of colors (6 KB each, the three thirds in order)
    pbank = CODE_BANKS + len(banks)
    logo = open(os.path.join(RUST, 'assets', 'logo.bin'), 'rb').read()
    for k, name in enumerate(('title', 'end')):
        # data/pictures/title.png and end.png (256 x 192, TI colors) when
        # there; otherwise the PC's picture, which is also written there
        # as the starting point for editing
        png = os.path.join(ROOT, 'data', 'pictures', name + '.png')
        if os.path.exists(png):
            pat, col = png_picture(png)
        else:
            pat, col = bitmap_picture(logo[0x4000 * k:0x4000 * (k + 1)])
            write_png_picture(png, pat, col)
        banks.append(bytes(pat).ljust(0x2000, b'\0'))
        banks.append(bytes(col).ljust(0x2000, b'\0'))
    assert CODE_BANKS + len(banks) <= TOTAL_BANKS - 1, 'no bank left for the pictures'
    with open(os.path.join(GEN, 'pictures.asm'), 'w') as f:
        f.write('* generated by tools/convert.py: the title and end pictures\n')
        f.write('PICBK  EQU >%04X            bank %d: title patterns, then colors, end patterns, colors\n'
                % (0x6000 + 2 * pbank, pbank))
    print('pictures: title and end in banks %d-%d' % (pbank, pbank + 3))
    # a custom bunker (data/optionz.dat, from the BCW Editor), if there:
    # menu option E plays it; a copy on the disk (DSK1.OPTIONZ) comes first
    optz = os.path.join(ROOT, 'data', 'optionz.dat')
    zbank = 0
    if os.path.exists(optz):
        blob = open(optz, 'rb').read()
        assert len(blob) == 0x4000, 'optionz.dat must be 16384 bytes, not %d' % len(blob)
        assert CODE_BANKS + len(banks) + 2 <= TOTAL_BANKS - 1, 'no bank left for optionz.dat'
        zbank = CODE_BANKS + len(banks)
        banks.append(blob[:0x2000])
        banks.append(blob[0x2000:])
        print('custom bunker: data/optionz.dat in banks %d-%d (menu E)' % (zbank, zbank + 1))
    with open(os.path.join(GEN, 'pictures.asm'), 'a') as f:
        f.write('OPTZBK EQU >%04X            the custom bunker, optionz.dat (0: none)\n'
                % ((0x6000 + 2 * zbank) if zbank else 0))
    while CODE_BANKS + len(banks) < TOTAL_BANKS:
        banks.append(bytes(0x2000))
    open(os.path.join(BUILD, 'databanks.bin'), 'wb').write(b''.join(banks))


if __name__ == '__main__':
    main()
