"""Without the 32K memory expansion (MAME with no PEB) the game shows
"BCW 2D NEEDS THE 32K / MEMORY EXPANSION." instead of crashing."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h


class No32K(h.TI99):
    def rb(self, a):
        a &= 0xFFFF
        if 0x2000 <= a < 0x4000 or a >= 0xA000:
            return 0
        return super().rb(a)

    def wb(self, a, v):
        a &= 0xFFFF
        if 0x2000 <= a < 0x4000 or a >= 0xA000:
            return
        super().wb(a, v)


ti = No32K(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
ti.start()
for _ in range(20):
    ti.run_frame()
rows = [bytes(ti.vdp.ram[32 * r:32 * r + 32]).decode('latin-1').strip() for r in (10, 12)]
ok = rows == ['BCW 2D NEEDS THE 32K', 'MEMORY EXPANSION.']
print('no 32K: %r %s' % (rows, 'OK' if ok else 'WRONG'))
sys.exit(0 if ok else 1)
