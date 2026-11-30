"""The keyboard: CTRL+T and FCTN+T send the PC's Ctrl-T (14h, use the tool
kit), CTRL+K and FCTN+K send Ctrl-K (0Bh, use the keys), FCTN+9 sends Esc
(1Bh), and plain T and K stay 't' and 'k'. Watches every key KSCAN queues
(KPUSH) while the game runs."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h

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
for _ in range(60):
    ti.run_frame()

kpush_pc, kpush_bank = h.label_bank(lst, 'KPUSH')


def queued(keys):
    """The key codes KSCAN queues while KEYS are held (60000 instructions)."""
    got = []
    ti.keys = set(keys)
    n = 0
    while n < 60000:
        if ti.pc == kpush_pc and ti.bank == kpush_bank:
            got.append(ti.reg(0) >> 8)
        ti.step()
        n += 1
    ti.keys = set()
    for _ in range(40):
        ti.run_frame()
    return got


ok = True
for keys, want in ((['CTRL', 'T'], 0x14), (['FCTN', 'T'], 0x14), (['CTRL', 'K'], 0x0B),
                   (['FCTN', 'K'], 0x0B), (['T'], ord('t')), (['K'], ord('k')),
                   (['FCTN', '9'], 0x1B)):         # (Esc last: it saves and ends the game)
    got = queued(keys)
    good = got == [want]
    ok &= good
    print('%-12s -> %-12s %s' % ('+'.join(keys), ' '.join('%02X' % g for g in got) or 'nothing',
                                 'OK' if good else 'WRONG (want %02X)' % want))
sys.exit(0 if ok else 1)
