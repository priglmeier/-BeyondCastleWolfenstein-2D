"""Saving when the packed game does not fit: the save area is shrunk to
2 KB in the ROM image, Esc in a game must show "Not saved" on the bottom
row, put resumeGame back, and let the game go on."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
L = lambda n: h.label(lst, n)
banks = h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin'))
segs, bank = h.label_bank(lst, 'SEGS')
b = bytearray(banks[bank])
o = segs - 0x6000
for k, n in enumerate((0x0400, 0x0200, 0x0100, 0x0100)):    # 2 KB in all
    b[o + 6 * k + 4], b[o + 6 * k + 5] = n >> 8, n & 0xFF
banks[bank] = bytes(b)
ti = h.TI99(banks)
ti.start()
ti.run_until(L('TITLE'))


def press(keys, down=20, up=80):
    ti.keys = set(keys)
    for _ in range(down):
        ti.run_frame()
    ti.keys = set()
    for _ in range(up):
        ti.run_frame()


def run_to(name, limit):
    pc, bk = h.label_bank(lst, name)
    for _ in range(limit // 5000):
        for _ in range(5000):
            if ti.pc == pc and (ti.bank == bk or pc < 0x6000 or bk == 0 and pc < 0x6200):
                return
            ti.step()
        ti.vdp.frame_end()
    raise RuntimeError(name + ' not reached')


press(['ENTER'], up=200)
press(['C'])
press(['ENTER'], up=10)
ti.run_until(L('ML1'), limit=3000000)
resume = ti.rb(0x25FB)
ti.keys = {'FCTN', '9'}                  # Esc
run_to('SVFAIL', 30000000)
ti.keys = set()
run_to('ML1', 8000000)                 # the game goes on
row = ''.join(chr(c - 32) if 64 <= c < 160 else ' ' for c in ti.vdp.ram[0x1800 + 23 * 32:0x1800 + 24 * 32])
ok = 'Not saved' in row and ti.rb(0x25FB) == resume and ti.rw(0xA240) != 0xB5C2
print('not saved: bottom row "%s", resumeGame %02X (was %02X), no save marker: %s'
      % (row.strip(), ti.rb(0x25FB), resume, 'OK' if ok else 'WRONG'))
sys.exit(0 if ok else 1)
