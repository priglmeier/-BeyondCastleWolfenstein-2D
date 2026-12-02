"""Saving in memory: start a game (menu C), Esc saves it, the space bar
goes back to the title, menu D resumes it. Checks the packed save against
tools/pack.py and the resumed bunker against the saved one, byte for byte."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import pack

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
L = lambda n: h.label(lst, n)
ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
ti.start()
ti.run_until(L('TITLE'))


def press(keys, down=20, up=80):
    ti.keys = set(keys)
    for _ in range(down):
        ti.run_frame()
    ti.keys = set()
    for _ in range(up):
        ti.run_frame()


press(['ENTER'], up=200)                 # the menu
press(['C'])
press(['ENTER'], up=10)
ti.run_until(L('ML1'), limit=3000000)    # the game is running
for _ in range(100):
    ti.run_frame()
ti.keys = {'FCTN', '9'}                  # Esc
ti.run_until(L('PACK'), limit=5000000)
ti.keys = set()
bunker = bytes(ti.ram[0xC000:0x10000])   # (before PACK squeezes it, SQZ)
cost = ti.run_until(L('PKEND'), limit=20000000)
packed = pack.pack(bunker)
ti.run_until(L('SVW'), limit=200000)
n = ti.rw(0xA242)
segs = [('ram', 0xA454, 0x0B0C), ('ram', 0xB450, 0x0BB0), ('vdp', 0x2800, 0x0FD8)]
stream = b''
for kind, a, size in segs:
    stream += bytes(ti.ram[a:a + size] if kind == 'ram' else ti.vdp.ram[a:a + size])
ok = stream[:n] == packed and ti.rw(0xA240) == 0xB5C2
print('save: %d bytes packed into %d, %d instructions (about %.1f s on a TI); %s'
      % (len(bunker), n, cost, cost / 250000, 'matches tools/pack.py' if ok else 'DIFFERS from tools/pack.py'))
ti.keys = {' '}                          # back to the title
ti.run_until(L('TITLE'), limit=3000000)
ti.keys = set()
press(['ENTER'], up=300)                 # the menu: D is there
press(['D'])
press(['ENTER'], up=10)
ti.run_until(L('ML1'), limit=5000000)
same = bytes(ti.ram[0xC000:0x10000]) == bunker
print('resume (menu D): the bunker %s' % ('matches the saved one' if same else 'DIFFERS from the saved one'))
sys.exit(0 if ok and same else 1)
