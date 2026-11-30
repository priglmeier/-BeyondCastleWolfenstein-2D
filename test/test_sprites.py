#!/usr/bin/env python3
"""Sprite check: plays key scripts on the headless TI and, every time the
sprite list has been written (PUTSPR at PSEND), checks that

  - the sprite list holds every character sprite exactly once (plus the
    pass badge's two sprites first while it shows), each at its shown
    place (SACUR) with its pattern and color (SABUF);
  - each character's sprites sit where its cell and picture put them
    (by the next frame: the list is built a frame ahead)
    (the player at V4E5, a guard at its slot's cell; ADDCH: x = column*32
    + 4 + dx, y = row*16 + 15 + dy), in the character's own patterns;
  - the patterns in video memory are the picture's (the variant in the
    sprite banks that GRPVAR says the group shows);
  - on a scan line with more than 4 sprites, every character is shown
    whole at least once in 4 frames (the turns, PUTSPR);
  - nothing is shown below the room (rows 168-191, the status rows).

    python3 test/test_sprites.py [SEED ...] [--keys FILE] [--polls N] [--crowd]

--crowd puts 6 guards on the player's row in the first room (TI only), so
every line through them has 7 characters' sprites.
"""
import os, sys, io
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, 'tools'), os.path.join(ROOT, 'test')]
import qa, ti99harness as h

LST = os.path.join(ROOT, 'build', 'bcw2d.lst')
SABUF, NSPRT, SACUR, CHN, CHST = 0xA000, 0xA204, 0xB220, 0xB0A2, 0xB0A6
GRPVAR, BADGT, SAFLSH, SATAB, SPTAB = 0xB260, 0xA1F4, 0xA226, 0x1B00, 0x3800
ROOM_INDEX, V4E5 = 0x25E2, 0x25E5


def gen_equ(name):
    for f in os.listdir(os.path.join(ROOT, 'src', 'gen')):
        for line in open(os.path.join(ROOT, 'src', 'gen', f)):
            p = line.split()
            if len(p) >= 3 and p[0] == name and p[1] == 'EQU':
                v = p[2]
                return int(v[1:], 16) if v.startswith('>') else int(v)
    raise KeyError(name)


class Check:
    def __init__(self, run):
        self.run, self.ti = run, run.ti
        self.sbank = (gen_equ('SPRBK0') - 0x6000) // 2
        self.per = gen_equ('SPRPER')
        self.errors, self.checks, self.seen = [], 0, {}
        self.crowded = {}
        self.crowd = 0             # sprite updates with a crowded line
        self.now, self.before = set(), set()          # character -> frames in a row not shown whole

    def err(self, msg):
        if len(self.errors) < 40:
            self.errors.append('poll %d: %s' % (self.run.polls, msg))

    def serr(self, msg):
        # the list is written at the start of a frame and built for it the
        # frame before (FRMUPD), so it may be a frame behind the game: a
        # difference counts when it is there two sprite updates in a row
        self.now.add(msg)
        if msg in self.before:
            self.err(msg)

    def w(self, a):
        return self.ti.rw(a)

    def variant(self, v):
        bank = self.ti.banks[self.sbank + v // self.per]
        o = 212 * (v % self.per)
        return bank[o:o + 212]

    def __call__(self, run, bank):
        ti, vr = self.ti, self.ti.vdp.ram
        if bank not in (0,) and bank < 36:
            return
        if self.w(SAFLSH) or not self.w(0xB0EC):     # the flash; no room shown (LIVE)
            return
        if ti.rb(ROOM_INDEX) != (self.w(self.roomno()) & 0xFF):   # the next room is coming
            return
        self.checks += 1
        self.before, self.now = self.now, set()
        n = self.w(NSPRT)
        tab = 0x1B00 + 0x1B80 - self.w(0xB0E4)      # the table being written (not shown yet)
        sat = [tuple(vr[tab + 4 * i:tab + 4 * i + 4]) for i in range(32)]
        # (the end marker is written after PSEND)
        k = 0
        if self.w(BADGT):
            k = 2
        chn = self.w(CHN)
        starts = [self.w(CHST + 2 * c) for c in range(chn + 1)]
        want = {}
        for i in range(n):
            y, x = ti.rb(SACUR + 2 * i), ti.rb(SACUR + 2 * i + 1)
            if (y, x) != (ti.rb(SABUF + 4 * i), ti.rb(SABUF + 4 * i + 1)):
                self.err('sprite %d shown at %d,%d, its place is %d,%d' % (i, y, x, ti.rb(SABUF + 4 * i), ti.rb(SABUF + 4 * i + 1)))
            want[(y, x, ti.rb(SABUF + 4 * i + 2), ti.rb(SABUF + 4 * i + 3))] = want.get((y, x, ti.rb(SABUF + 4 * i + 2), ti.rb(SABUF + 4 * i + 3)), 0) + 1
            if 167 <= y < 0xC0 + 0x10 and y != 0xD0:
                self.err('sprite %d below the room (y %d)' % (i, y))
        got = {}
        for e in sat[k:k + n]:
            got[e] = got.get(e, 0) + 1
        if got != want:
            self.err('the sprite list (%d) differs from the characters\' sprites: missing %s, extra %s' % (
                n, [e for e in want if got.get(e, 0) < want[e]][:4], [e for e in got if want.get(e, 0) < got[e]][:4]))
        if starts and starts[-1] != n:
            self.err('the characters end at sprite %d, %d in use' % (starts[-1], n))
        # who is who: the player first (in his room), then the guard slots
        cells, groups = [], []
        cur = self.curbas()
        if ti.rb(ROOM_INDEX) == (self.w(self.roomno()) & 0xFF):
            cells.append(ti.rb(V4E5)); groups.append(0)
        for s in range(8):
            t = ti.rb(cur + 0x80 + 16 * s)
            if t & 0xF0 == 0x10 and (cur != 0x2697 or ti.rw(0xB400 + 2 * s)):   # drawn on the PC (GVIS)
                cells.append(ti.rb(cur + 0x80 + 16 * s + 1)); groups.append(s + 1)
        if len(cells) != chn:
            self.serr('%d characters in the list, %d in the room' % (chn, len(cells)))
            return
        for c in range(chn):
            g, cell = groups[c], cells[c]
            v = self.w(GRPVAR + 2 * g)
            rec = self.variant(v)
            cnt = rec[0]
            self.seen[v] = self.seen.get(v, 0) + 1
            if starts[c + 1] - starts[c] != cnt:
                self.serr('character %d (group %d) has %d sprites, its picture %d' % (c, g, starts[c + 1] - starts[c], cnt))
                continue
            for j in range(cnt):
                i = starts[c] + j
                dx, dy, col = rec[1 + 3 * j], rec[2 + 3 * j], rec[3 + 3 * j]
                dx = dx - 256 if dx > 127 else dx
                dy = dy - 256 if dy > 127 else dy
                ey = ((cell >> 3) * 16 + 15 + dy) & 0xFF
                ex = ((cell & 7) * 32 + 4 + dx) & 0xFF
                y, x, pat, cc = (ti.rb(SABUF + 4 * i + q) for q in range(4))
                if (y, x) != (ey, ex):
                    self.serr('character %d (group %d, cell %d) sprite %d at %d,%d, should be %d,%d' % (c, g, cell, j, y, x, ey, ex))
                if pat != (g * 6 + j) * 4 or (cc & 15) != col:
                    self.err('character %d sprite %d pattern %d color %d, should be %d, %d' % (c, j, pat, cc & 15, (g * 6 + j) * 4, col))
                vp = bytes(vr[SPTAB + pat * 8:SPTAB + pat * 8 + 32])
                if vp != bytes(rec[20 + 32 * j:52 + 32 * j]):
                    self.err('character %d (group %d) sprite %d: the pattern in video memory is not picture %d\'s' % (c, g, j, v))
        # turns: on lines with more than 4 sprites, who is shown whole
        lines = [0] * 256
        drawn = set()
        for idx, (y, x, p, cc) in enumerate(sat[:k + n]):
            ok = True
            for l in range(y + 1, y + 17):
                if l < 192:
                    lines[l] += 1
                    if lines[l] > 4:
                        ok = False
            if ok:
                drawn.add(idx)
        if len(drawn) < k + n:
            self.crowd += 1
        for c in range(chn):
            whole = all(sat.index(tuple(ti.rb(SABUF + 4 * i + q) for q in range(4)), k) in drawn
                        for i in range(starts[c], starts[c + 1])) if starts[c + 1] > starts[c] else True
            key = (groups[c], cells[c])
            if whole:
                self.crowded[key] = 0
            else:
                self.crowded[key] = self.crowded.get(key, 0) + 1
                if self.crowded[key] == 5 * max(1, chn):
                    self.err('character %d (group %d) not shown whole for %d sprite updates' % (c, groups[c], self.crowded[key]))

    def curbas(self):
        return self.w(self.addr('CURBAS'))

    def roomno(self):
        return self.addr('ROOMNO')

    _a = {}
    def addr(self, name):
        if name not in self._a:
            for line in open(os.path.join(ROOT, 'src', 'main.asm')):
                p = line.split()
                if len(p) >= 3 and p[0] == name and p[1] == 'EQU':
                    self._a[name] = int(p[2][1:], 16)
        return self._a[name]


def main():
    args = sys.argv[1:]
    polls = 3000
    if '--polls' in args:
        i = args.index('--polls'); polls = int(args[i + 1]); del args[i:i + 2]
    crowd = '--crowd' in args
    if crowd:
        args.remove('--crowd')
    runs = []
    while '--keys' in args:
        i = args.index('--keys'); runs.append((args[i + 1], open(args[i + 1]).read())); del args[i:i + 2]
    for s in args or ([] if runs else ['9']):
        runs.append(('walk %s' % s, qa.walk(int(s), 3000)))
    bad = 0
    psend = h.label_bank(LST, 'PSEND')[0]
    for name, keys in runs:
        t = qa.TIRun(keys, polls, io.StringIO())
        chk = Check(t)
        t.pc_hooks[psend] = chk
        if crowd:                                   # guards on the player's row
            done = []
            def poke(run, frame):
                ti = run.ti
                if done or not ti.rw(0xB0EC) or ti.rb(V4E5) != 36:
                    return
                base = 0x2697 + 0x80                 # the live room's slots (C_V597)
                for s_, cell in enumerate((32, 33, 34, 35, 37, 38)):
                    for q in range(16):
                        ti.wb(base + 16 * s_ + q, 0)
                    ti.wb(base + 16 * s_, 0x10)
                    ti.wb(base + 16 * s_ + 1, cell)
                    ti.wb(base + 16 * s_ + 2, 4)
                    ti.wb(0xB400 + 2 * s_, 0xFF)             # drawn (GVIS)
                done.append(1)
            t.frame_hook = poke
        if os.environ.get('SPR_SELFTEST'):          # the check must catch a bad pattern
            def spoil(run, frame):
                if frame % 50 == 0:
                    run.ti.vdp.ram[SPTAB + 5] ^= 0xFF
            t.frame_hook = spoil
        t.run()
        print('%s: %d sprite updates checked, %d problems' % (name, chk.checks, len(chk.errors)))
        print('    updates with a line of more than 4 sprites: %d' % chk.crowd)
        few = sorted(v for v in chk.seen if chk.variant(v)[0] <= 2)
        print('    pictures shown: %d different%s' % (len(chk.seen),
              '; with only 2 sprites (head and body, no legs): %s' % few if few else ''))
        for e in chk.errors[:20]:
            print('   ', e)
        bad += bool(chk.errors)
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
