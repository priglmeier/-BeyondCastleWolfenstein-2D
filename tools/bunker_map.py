#!/usr/bin/env python3
"""Floor maps of a saved game's bunker, with the way out (Greg, Nov 2026).

Reads the saved game on a disk image (DSK1.BCW2DSAVE, as tools/
test_save_disk.py writes it), lays each floor's rooms out by their
left/right/up/down exits (as the BCW Editor does) and draws every room's
walls and objects. The shortest way from the player's room to room 1
(the way out of the bunker) is drawn in yellow, floor by floor; the
exit door (stairs or elevator) to the next floor is marked. The target
room 60 is outlined in red.

usage: tools/bunker_map.py [DISK.dsk] [OUTDIR]
  (default BCW2D_99er/BCW_FINAL.dsk; maps go to OUTDIR, default
  BCW2D_99er/maps: floor_N.png)
"""
import os, sys
from collections import deque
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import tidisk, pack

CW, CH = 12, 8          # a cell, pixels
RW, RH = 8 * CW, 9 * CH  # a room
GAP = 36
TARGET = 0x3C
COL = {'wall': (230, 80, 230), 'door': (0, 220, 220), 'guard': (255, 70, 70), 'officer': (255, 160, 0),
       'closet': (150, 150, 150), 'alarm': (255, 255, 0), 'bpd': (255, 0, 255), 'path': (255, 230, 0),
       'bg': (0, 0, 0), 'text': (255, 255, 255), 'start': (0, 255, 0), 'target': (255, 0, 0)}


def load(disk):
    files = tidisk.read_image(open(disk, 'rb').read())
    data = b''.join(files['BCW2DSAVE'])
    n = int.from_bytes(data[:2], 'big')
    return pack.unpack(data[4:4 + n])


def floor_of(r):
    return 1 if r < 0x19 else 2 if r < 0x31 else 3


def main():
    args = sys.argv[1:]
    disk = args[0] if args else os.path.join(ROOT, 'BCW2D_99er', 'BCW_FINAL.dsk')
    out = args[1] if len(args) > 1 else os.path.join(ROOT, 'BCW2D_99er', 'maps')
    os.makedirs(out, exist_ok=True)
    s9 = load(disk)
    room = lambda r: s9[r * 256:(r + 1) * 256]
    var = lambda off: s9[4 + off - 0x5C0]
    start = var(0x5E2)
    used = [r for r in range(1, 64) if any(room(r)[:0x48])]
    ex = {r: dict(zip(('L', 'R', 'U', 'D', 'X'), room(r)[0x49:0x4E])) for r in used}
    # the shortest way to room 1, through any exit
    prev, q = {start: None}, deque([start])
    while q:
        r = q.popleft()
        for d in 'LRUDX':
            n = ex[r][d]
            if n in ex and n not in prev:
                prev[n] = r
                q.append(n)
    path, r = [], 1
    while r is not None:
        path.append(r)
        r = prev.get(r)
    path.reverse()
    print('way out:', ' -> '.join(str(r) for r in path))
    # lay each floor out by its exits, from the room the way enters it
    # (one-way exits can disagree: a room whose place is taken goes to the
    # nearest free place)
    pos = {}
    taken = {}
    def put(r, p):
        f = floor_of(r)
        x, y = p
        k = 0
        while (f, x, y) in taken:
            k += 1
            x, y = p[0] + k, p[1]
        pos[r] = (x, y)
        taken[(f, x, y)] = r
    firsts = []
    for r in path:
        if floor_of(r) not in [floor_of(x) for x in firsts]:
            firsts.append(r)
    for r0 in firsts + used:
        if r0 in pos:
            continue
        if r0 in firsts:
            put(r0, (0, 0))
        else:                                    # not reached from the way: beside the rest
            xs0 = [p[0] for (f, *p) in [(k[0], k[1], k[2]) for k in taken] if f == floor_of(r0)]
            put(r0, (max(xs0) + 1 if xs0 else 0, 0))
        q = deque([r0])
        while q:
            a = q.popleft()
            for d, (dx, dy) in (('L', (-1, 0)), ('R', (1, 0)), ('U', (0, -1)), ('D', (0, 1))):
                n = ex[a][d]
                if n in ex and n not in pos and floor_of(n) == floor_of(a):
                    put(n, (pos[a][0] + dx, pos[a][1] + dy))
                    q.append(n)
    try:
        font = ImageFont.truetype('DejaVuSans-Bold.ttf', 13)
        small = ImageFont.truetype('DejaVuSans.ttf', 11)
    except OSError:
        font = small = ImageFont.load_default()
    for fl in (1, 2, 3):
        rooms = [r for r in used if floor_of(r) == fl]
        xs = [pos[r][0] for r in rooms]; ys = [pos[r][1] for r in rooms]
        x0, y0 = min(xs), min(ys)
        W = max((max(xs) - x0 + 1) * (RW + GAP) + GAP, 560)
        H = (max(ys) - y0 + 1) * (RH + GAP) + GAP + 80
        img = Image.new('RGB', (W, H), COL['bg'])
        dr = ImageDraw.Draw(img)
        org = lambda r: (GAP + (pos[r][0] - x0) * (RW + GAP), 80 + GAP // 2 + (pos[r][1] - y0) * (RH + GAP))
        for r in rooms:
            ox, oy = org(r)
            b = room(r)
            for c in range(72):
                v = b[c]
                cx, cy = ox + (c % 8) * CW, oy + (c // 8) * CH
                if v & 0x10:
                    dr.rectangle((cx + 2, cy + 1, cx + CW - 3, cy + CH - 2), fill=COL['door'])
                if v & 1: dr.line((cx, cy, cx, cy + CH), fill=COL['wall'], width=2)
                if v & 2: dr.line((cx + CW, cy, cx + CW, cy + CH), fill=COL['wall'], width=2)
                if v & 4: dr.line((cx, cy, cx + CW, cy), fill=COL['wall'], width=2)
                if v & 8: dr.line((cx, cy + CH, cx + CW, cy + CH), fill=COL['wall'], width=2)
            for i in range(8):
                t, cell = b[0x80 + 16 * i], b[0x81 + 16 * i]
                if not t or cell >= 72:
                    continue
                cx, cy = ox + (cell % 8) * CW + CW // 2, oy + (cell // 8) * CH + CH // 2
                k = {0x10: 'guard', 0x20: 'closet', 0x30: 'alarm', 0x50: 'officer', 0x60: 'bpd'}.get(t & 0xF0)
                if k == 'guard':
                    dr.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=COL['guard'])
                elif k:
                    dr.rectangle((cx - 3, cy - 3, cx + 3, cy + 3), fill=COL[k])
            outline = COL['start'] if r == start else COL['target'] if r == TARGET else None
            if outline:
                dr.rectangle((ox - 4, oy - 4, ox + RW + 4, oy + RH + 4), outline=outline, width=3)
            dr.text((ox, oy - 15), 'Room %d' % r, fill=COL['text'], font=small)
            if ex[r]['X'] in ex:
                dr.text((ox + RW - 50, oy - 15), 'to %d' % ex[r]['X'], fill=COL['door'], font=small)
            if r == 1:
                dr.text((ox, oy + RH + 2), 'way out', fill=COL['start'], font=small)
        # the way, on this floor
        seg = [r for r in path if floor_of(r) == fl]
        cen = lambda r: (org(r)[0] + RW // 2, org(r)[1] + RH // 2)
        for a, b2 in zip(path, path[1:]):
            if floor_of(a) == fl and floor_of(b2) == fl:
                dr.line(cen(a) + cen(b2), fill=COL['path'], width=4)
        for k, r in enumerate(seg):
            x, y = cen(r)
            dr.ellipse((x - 9, y - 9, x + 9, y + 9), fill=COL['path'])
            dr.text((x - 4 if path.index(r) + 1 < 10 else x - 8, y - 8), str(path.index(r) + 1), fill=(0, 0, 0), font=font)
        title = 'Floor %d' % fl + ('   (the player starts in room %d, green)' % start if floor_of(start) == fl else '')
        dr.text((GAP, 8), title, fill=COL['text'], font=font)
        dr.text((GAP, 26), 'Yellow: the way out, in order. Cyan: a door (cyan "to N": stairs to room N).',
                fill=COL['text'], font=small)
        dr.text((GAP, 40), 'Red dot: guard. Orange: desk officers. Grey: closet. Yellow square: alarm box.',
                fill=COL['text'], font=small)
        dr.text((GAP, 54), 'Magenta square: bulletproof door. Red frame: room 60 (the bomb).',
                fill=COL['text'], font=small)
        img = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
        path_png = os.path.join(out, 'floor_%d.png' % fl)
        img.save(path_png)
        print(path_png)


if __name__ == '__main__':
    main()
