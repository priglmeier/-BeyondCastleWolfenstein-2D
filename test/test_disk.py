"""Saving to disk (src/disk.asm), on the headless TI with a pretend disk
controller at CRU >1100: a DSR ROM with DSK1 and a power-up routine, whose
file work is done here in Python (INTERNAL FIXED 128 files in a dict).
The power-up routine writes junk over the controller's video memory
(>37D8->3FFF) and the console's scratchpad areas, as a real one may.

  1. A drive with an empty disk: start-up finds no saved game; Esc saves
     in memory and to DSK1.BCW2DSAVE ("Game saved to disk ..."), and the
     file holds the packed game.
  2. Turned off and on: start-up reads the file, menu D appears, and
     resumes the same bunker.
  3. No disk in the drive: "Disk error, saved in memory only", the game
     is still saved in memory, and start-up later finds nothing.
  4. No disk controller: "Game saved ..." (test_save.py covers the rest).
  5. DSK1.OPTIONZ (a custom bunker): menu E appears, and plays it.
  6. No custom bunker: no E.
(A custom bunker built into the cartridge, data/optionz.dat, is not
covered here: the build has none unless Greg adds one.)"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
L = lambda n: h.label(lst, n)
LB = lambda n: h.label_bank(lst, n)  # (address, bank): code in a bank shares addresses with the others
CART = h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin'))
DSR, PWR = 0x4040, 0x4050


def rom():
    r = bytearray(0x2000)
    r[0:4] = b'\xAA\x01\x00\x00'
    r[4:6] = (0x4030).to_bytes(2, 'big')        # power-up list
    r[8:10] = (0x4010).to_bytes(2, 'big')       # DSR list
    r[0x10:0x1B] = b'\x00\x00' + DSR.to_bytes(2, 'big') + b'\x04DSK1' + b'\x00'
    r[0x30:0x34] = b'\x00\x00' + PWR.to_bytes(2, 'big')
    r[0x40:0x42] = r[0x50:0x52] = b'\x10\xFF'   # (JMP $: never run)
    return r


class DiskTI(h.TI99):
    def __init__(self, files, disk_in=True):
        super().__init__(CART)
        self.rom, self.files, self.disk_in = rom(), files, disk_in
        self.ops = []

    def card(self):
        return self.cru.get(0x1100 >> 1, 0)

    def rb(self, a):
        a &= 0xFFFF
        if 0x4000 <= a < 0x6000:
            return self.rom[a - 0x4000] if self.card() else 0
        return super().rb(a)

    def rw(self, a):
        a &= 0xFFFE
        if 0x4000 <= a < 0x6000:
            return (self.rb(a) << 8) | self.rb(a + 1)
        return super().rw(a)

    def step(self):
        if self.card() and self.pc in (DSR, PWR):
            if self.pc == PWR:
                self.powerup()
                self.pc = self.reg(11)
            else:
                self.dsr()
                self.pc = (self.reg(11) + 2) & 0xFFFF
            return
        super().step()

    def powerup(self):
        assert self.wp == 0x83E0, 'power-up not called with the console workspace'
        v = self.vdp.ram
        v[0x37D8:0x4000] = bytes([0xE5]) * (0x4000 - 0x37D8)
        v[0x37D8:0x37DD] = b'\xAA\x3F\xFF\x11\x03'
        for a in range(0x834A, 0x8370):                 # junk where DSRs work
            self.ram[a] = 0xA5
        self.ww(0x8370, 0x37D7)

    def dsr(self):
        v = self.vdp.ram
        assert self.wp == 0x83E0 and self.reg(12) == 0x1100
        pab = self.rw(0x8356) - self.rw(0x8354) - 10
        op, flags = v[pab], v[pab + 1] & 0x1F
        buf = (v[pab + 2] << 8) | v[pab + 3]
        rec = (v[pab + 6] << 8) | v[pab + 7]
        name = bytes(v[pab + 10:pab + 10 + v[pab + 9]]).decode()
        err = 0
        if not self.disk_in:
            err = 6                                     # device error
        elif op == 0:                                   # OPEN
            assert v[pab + 4] == 128 and flags & 0x18 == 0x08, 'not INTERNAL FIXED 128'
            if flags & 6 == 2:
                self.files[name] = []
            elif name not in self.files:
                err = 7
        elif op == 3:                                   # WRITE
            self.files[name].append(bytes(v[buf:buf + 128]))
            rec += 1
        elif op == 2:                                   # READ
            f = self.files[name]
            if rec >= len(f):
                err = 5
            else:
                v[buf:buf + 128] = f[rec]
                rec += 1
        elif op != 1:
            err = 3
        v[pab + 6], v[pab + 7] = rec >> 8, rec & 0xFF
        v[pab + 1] = (err << 5) | flags
        self.ops.append((op, err))
        for a in range(0x834A, 0x8370):
            self.ram[a] = 0x5A


def press(ti, keys, down=20, up=80):
    ti.keys = set(keys)
    for _ in range(down):
        ti.run_frame()
    ti.keys = set()
    for _ in range(up):
        ti.run_frame()


def row(ti, r):
    nt = 0x1800 + 32 * r
    return ''.join(chr(b - 32) if 64 <= b < 160 else ' ' for b in ti.vdp.ram[nt:nt + 32]).rstrip()


def play_and_save(ti):
    """Menu C, a few steps, Esc. Returns the bunker saved."""
    press(ti, ['ENTER'], up=200)
    press(ti, ['C'])
    press(ti, ['ENTER'], up=10)
    ti.run_until(L('ML1'), limit=3000000)
    for k in ('D', 'D', 'X'):
        press(ti, [k], down=10, up=60)
    ti.keys = {'FCTN', '9'}
    ti.run_until(LB('DSAVE')[0], limit=30000000, bank=LB('DSAVE')[1] or None)   # packed, about to write the disk
    ti.keys = set()
    bunker = bytes(ti.ram[0xC000:0x10000])
    before = bytes(ti.ram[0x8320:0x8400])      # (not the workspace)
    ti.run_until(LB('SVDSK')[0], limit=30000000, bank=LB('SVDSK')[1] or None)
    ti.scratch_same = bytes(ti.ram[0x8320:0x8400]) == before
    ti.run_until(LB('SVW')[0], limit=30000000, bank=LB('SVW')[1] or None)
    return bunker


def resume(ti):
    ops = len(ti.ops)
    press(ti, ['ENTER'], up=300)
    ti.menu_ops = len(ti.ops) - ops             # disk uses for the menu
    menu = row(ti, 13)
    ti.menu_clean = all(row(ti, r).strip() == '' for r in (16, 17, 19, 20, 21))   # (22: Press H for help)
    press(ti, ['D'])
    ops = len(ti.ops)
    press(ti, ['ENTER'], up=10)
    ti.d_ops = len(ti.ops) - ops                # and for D
    ti.run_until(L('ML1'), limit=5000000)
    return menu, bytes(ti.ram[0xC000:0x10000])


ok = True
def check(what, good):
    global ok
    ok &= bool(good)
    print('%-58s %s' % (what, 'OK' if good else 'WRONG'))


# 1. an empty disk
files = {}
ti = DiskTI(files)
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
check('1. start-up: disk controller found at >1100', ti.rw(0xB412) == 0x1100)
check('   no file on the disk: no saved game, no custom bunker', ti.rw(0xA240) != 0xB5C2 and ti.ops == [(0, 7), (0, 7)] and ti.rw(0xB424) == 0)
bunker = play_and_save(ti)
check('   Esc: "%s"' % row(ti, 11), row(ti, 11) == '   Game saved to disk ...')
recs = files.get('DSK1.BCW2DSAVE', [])
data = b''.join(recs)
n = ti.rw(0xA242)
segs = [('ram', 0xA454, 0x0B0C), ('ram', 0xB450, 0x0BB0), ('vdp', 0x0800, 0x1000), ('vdp', 0x2800, 0x0FD8)]
stream = b''
for kind, a, size in segs:
    stream += bytes(ti.ram[a:a + size] if kind == 'ram' else ti.vdp.ram[a:a + size])
check('   the file: %d records, header and packed game match memory' % len(recs),
      data[:2] == n.to_bytes(2, 'big') and data[2:4] == ti.rw(0xA244).to_bytes(2, 'big')
      and data[4:4 + n] == stream[:n] and len(recs) == (n + 4 + 127) // 128)
check('   the scratchpad (>8320->83FF) after the disk use: as before', ti.scratch_same)
ti.keys = {' '}
ti.run_until(L('TITLE'), limit=20000000)
ti.keys = set()
ops = len(ti.ops)
for _ in range(60):
    ti.run_frame()
title_pic = ti.rw(0xA240) != 0xB5C2 and ti.vdp.reg[4] == 3   # the picture took the save's memory
menu, again = resume(ti)
check('   back at the title: the picture; no disk wait for the menu', title_pic and ti.menu_ops == 0)
check('   menu D reads the save from the disk', ti.d_ops > 0)
check('   menu D resumes the saved bunker', again == bunker)

# 2. turned off and on
ti = DiskTI(files)
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
check('2. start-up reads the start of DSK1.BCW2DSAVE (3 records)', ti.rw(0xB434) == 0xB5C2 and [o for o in ti.ops if o[0] == 2].__len__() == 3)
menu, again = resume(ti)
check('   no disk wait for the menu; D reads the save', ti.menu_ops == 0 and ti.d_ops > 0)
check('   the menu shows "%s"' % menu.strip(), menu.strip() == 'D) Resume game in progress.')
check('   the menu has no left-over disk data on it', ti.menu_clean)
check('   menu D resumes the bunker saved before', again == bunker)

# 3. no disk in the drive
ti = DiskTI({}, disk_in=False)
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
check('3. no disk in the drive: no saved game, no error', ti.rw(0xA240) != 0xB5C2)
play_and_save(ti)
check('   Esc: "%s"' % row(ti, 11), row(ti, 11) == 'Disk error, saved in memory only')
check('   saved in memory', ti.rw(0xA240) == 0xB5C2)

# 5. a custom bunker on the disk (DSK1.OPTIONZ): menu E plays it
opta = open(os.path.join(ROOT, 'data', 'optiona.dat'), 'rb').read()   # any bunker other than C's
zfiles = {'DSK1.OPTIONZ': [opta[i:i + 128] for i in range(0, 0x4000, 128)]}
ti = DiskTI(zfiles)
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
check('5. start-up: DSK1.OPTIONZ found', ti.rw(0xB424) != 0)
press(ti, ['ENTER'], up=300)
check('   the menu shows "%s"' % row(ti, 15).strip(), row(ti, 15).strip() == 'E) New game, custom bunker.')
press(ti, ['E'])
check('   E: "%s" below its box' % row(ti, 18).strip(), row(ti, 18).strip() == 'Press ENTER to begin...')
press(ti, ['ENTER'], up=10)
ti.run_until(L('ML1'), limit=20000000)
s9 = bytes(ti.ram[0xC004:0x10000])
mm = __import__('json').load(open(os.path.join(ROOT, 'build', 'memmap.json')))
check('   E plays the disk\'s bunker (rooms as in the file)',
      all(s9[r * 256 - 4 + 0x80:r * 256 - 4 + 0x100] == opta[r * 256 - 4 + 0x80:r * 256 - 4 + 0x100]
          for r in range(2, 64)))
check('   the screen is on again', ti.vdp.reg[1] & 0x40 != 0)

# 6. no custom bunker anywhere: no E, and E does nothing
ti = DiskTI({})
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
press(ti, ['ENTER'], up=300)
press(ti, ['E'])
check('6. no custom bunker: no E on the menu, E picks nothing',
      row(ti, 15).strip() == '' and row(ti, 18).strip() == '')

# 4. no disk controller
ti = h.TI99(CART)
ti.start()
ti.run_until(L('TITLE'), limit=20000000)
play_and_save(ti)
check('4. no disk controller: "%s"' % row(ti, 11), row(ti, 11) == '   Game saved ...')
sys.exit(0 if ok else 1)
