#!/usr/bin/env python3
"""Sprite sheet: every character picture in the cartridge (the sprite
banks), as shown and as its separate one-color 16x16 sprites, with who
uses it, and the pass/money badge and gunshot patterns.

    python3 tools/sprite_sheet.py     # after build.sh

Writes build/sprites/sprite_sheet.png (the pictures as shown),
sprite_layers.png (each picture's sprites one by one) and
sprite_details.txt."""
import os, sys, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
from convert import TI_RGB
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(ROOT, 'build', 'sprites')
COLOR_NAMES = ['transparent', 'black', 'medium green', 'light green', 'dark blue', 'light blue',
               'dark red', 'cyan', 'medium red', 'light red', 'dark yellow', 'light yellow',
               'dark green', 'magenta', 'gray', 'white']
DIRS = [0, 1, 2, 4, 5, 6, 8, 9, 10]


def gen():
    t = open(os.path.join(ROOT, 'src', 'gen', 'sprites.asm')).read()
    eq = dict(re.findall(r'^(\w+)\s+EQU\s+(\S+)', t, re.M))
    val = lambda s: int(s[1:], 16) if s.startswith('>') else int(s)
    tables = {}
    for name in ('PLYV', 'GRDV', 'BADGP'):
        m = re.search(r'^%s\n((?:\s+BYTE .*\n)+)' % name, t, re.M)
        tables[name] = [val(x) for x in re.findall(r'>[0-9A-F]+|\d+', ''.join(l.split('BYTE')[1] for l in m.group(1).splitlines()))]
    return {k: val(v) for k, v in eq.items()}, tables


def pattern16(p):
    """32 pattern bytes -> 16 rows of 16 bits (left column bytes 0-15)."""
    return [[(p[r + 16 * (c >> 3)] >> (7 - (c & 7))) & 1 for c in range(16)] for r in range(16)]


def font(n):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'):
        if os.path.exists(f):
            return ImageFont.truetype(f, n)
    return ImageFont.load_default()


def main():
    eq, tab = gen()
    banks = h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin'))
    sb, per = (eq['SPRBK0'] - 0x6000) // 2, eq['SPRPER']
    plyv, grdv = tab['PLYV'], tab['GRDV']
    n = max(plyv + grdv + [eq['FUEHV']]) + 1
    var = []
    for v in range(n):
        rec = banks[sb + v // per][212 * (v % per):212 * (v % per) + 212]
        lay = []
        for k in range(rec[0]):
            dx, dy, col = rec[1 + 3 * k], rec[2 + 3 * k], rec[3 + 3 * k]
            lay.append((dx - 256 if dx > 127 else dx, dy - 256 if dy > 127 else dy, col,
                        pattern16(rec[20 + 32 * k:52 + 32 * k])))
        var.append(lay)
    users = {v: [] for v in range(n)}
    for i, v in enumerate(plyv):
        d, g = (i % 121) // 11, i % 11
        if d in DIRS:
            users[v].append('player%s dir %d gun %d' % (' (dagger)' if i >= 121 else '', d, g))
    for i, v in enumerate(grdv):
        d, g = i // 11, i % 11
        if d in DIRS:
            users[v].append('guard dir %d gun %d' % (d, g))
    users[eq['FUEHV']].append('the Fuehrer (room 3Ch)')
    x0 = min(dx for l in var for dx, _, _, _ in l); x1 = max(dx + 16 for l in var for dx, _, _, _ in l)
    y0 = min(dy for l in var for _, dy, _, _ in l); y1 = max(dy + 16 for l in var for _, dy, _, _ in l)
    W, H = x1 - x0, y1 - y0
    os.makedirs(OUT, exist_ok=True)
    S, COLS = 4, 10
    f1, f2 = font(14), font(11)
    bg, grid = (24, 24, 32), (60, 60, 72)

    # the pictures as shown
    cw, ch = W * S + 16, H * S + 44
    rows = (n + COLS - 1) // COLS
    sheet = Image.new('RGB', (COLS * cw + 16, rows * ch + 60), bg)
    d = ImageDraw.Draw(sheet)
    d.text((16, 14), 'Beyond Castle Wolfenstein 2D (TI-99/4A): %d character pictures, 16x16 sprites, not magnified, '
           'shown %dx; box = the cell (32x16 pixels)' % (n, S), fill=(230, 230, 230), font=f1)
    for v, lay in enumerate(var):
        cx, cy = 8 + (v % COLS) * cw, 50 + (v // COLS) * ch
        img = Image.new('RGB', (W, H), (0, 0, 0))
        px = img.load()
        for dx, dy, col, p in reversed(lay):             # earlier sprites on top, as the VDP draws
            for r in range(16):
                for c in range(16):
                    if p[r][c]:
                        px[dx - x0 + c, dy - y0 + r] = TI_RGB[col]
        big = img.resize((W * S, H * S), Image.NEAREST)
        sheet.paste(big, (cx, cy))
        bd = ImageDraw.Draw(sheet)
        # the cell: 32 x 16 pixels; a sprite's dx counts from 4 pixels in
        bx, by = cx + (-4 - x0) * S, cy + (0 - y0) * S
        bd.rectangle((bx, by, bx + 32 * S - 1, by + 16 * S - 1), outline=grid)
        who = users[v][0] if users[v] else ''
        bd.text((cx, cy + H * S + 4), '#%d  %d sprites' % (v, len(lay)), fill=(230, 230, 230), font=f2)
        bd.text((cx, cy + H * S + 18), who[:34] + (' +%d' % (len(users[v]) - 1) if len(users[v]) > 1 else ''),
                fill=(160, 160, 170), font=f2)
    sheet.save(os.path.join(OUT, 'sprite_sheet.png'))

    # each picture's sprites, one by one
    S2 = 3
    lw = 16 * S2 + 8
    lay_h = 16 * S2 + 34
    img = Image.new('RGB', (16 + 70 + 6 * lw, 50 + n * lay_h), bg)
    d = ImageDraw.Draw(img)
    d.text((16, 14), 'Each picture\'s one-color 16x16 sprites (pattern, color, dx/dy from the cell)', fill=(230, 230, 230), font=f1)
    for v, lay in enumerate(var):
        y = 50 + v * lay_h
        d.text((16, y + 14), '#%d' % v, fill=(230, 230, 230), font=f1)
        for k, (dx, dy, col, p) in enumerate(lay):
            x = 86 + k * lw
            sp = Image.new('RGB', (16, 16), (0, 0, 0))
            q = sp.load()
            for r in range(16):
                for c in range(16):
                    if p[r][c]:
                        q[c, r] = TI_RGB[col]
            img.paste(sp.resize((16 * S2, 16 * S2), Image.NEAREST), (x, y))
            d.rectangle((x - 1, y - 1, x + 16 * S2, y + 16 * S2), outline=grid)
            d.text((x, y + 16 * S2 + 3), 'c%d %+d,%+d' % (col, dx, dy), fill=(160, 160, 170), font=f2)
    img.save(os.path.join(OUT, 'sprite_layers.png'))

    # details
    with open(os.path.join(OUT, 'sprite_details.txt'), 'w') as f:
        f.write('Beyond Castle Wolfenstein 2D (TI-99/4A): sprite details\n\n')
        f.write('Sprite size: 16x16 pixels (VDP register 1 = >C2: size bit on, magnify off),\n'
                'one color each. 32 sprites at once; at most 4 on one scan line.\n'
                'Each character (group g: 0 the player, 1-8 the room\'s object slots) owns\n'
                'the 6 sprite patterns 6g..6g+5 (pattern numbers 24g, 24g+4, ...; 4 per\n'
                '16x16 sprite) at >3800 in video memory, loaded from the sprite banks\n'
                '(%d pictures, %d a bank from bank %d, 212 bytes each) when its picture\n'
                'changes. A picture is 1-6 one-color sprites; dx/dy place each sprite\n'
                'from the cell (x = column*32 + 4 + dx, y = row*16 + 16 + dy).\n'
                'Guards: pants cyan, gun and feet white (2 colors a line).\n'
                'Other sprites: the pass/money badge (patterns 56-61, white, and 62, a black\n'
                'block behind it) and the gunshot flash (patterns 54-55).\n\n' % (n, per, sb))
        cnt = {}
        for lay in var:
            cnt[len(lay)] = cnt.get(len(lay), 0) + 1
        f.write('Sprites a picture: %s\n\n' % ', '.join('%d sprites: %d pictures' % (k, cnt[k]) for k in sorted(cnt)))
        for v, lay in enumerate(var):
            f.write('#%d: %d sprites; used by %s\n' % (v, len(lay), '; '.join(users[v]) or '(none)'))
            for k, (dx, dy, col, p) in enumerate(lay):
                f.write('    sprite %d: color %d (%s), dx %+d, dy %+d\n' % (k, col, COLOR_NAMES[col], dx, dy))
    print('%d pictures; sheets in %s' % (n, OUT))


if __name__ == '__main__':
    main()
