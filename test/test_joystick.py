"""Joystick 1: pushing up turns it on (as the PC's codeModify = 72h), the
stick moves the player, fire + a direction aims the gun, fire with the
stick centered shoots (a bullet is used)."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
L = lambda n: h.label(lst, n)
ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
ti.start()
ti.run_until(L('TITLE'))
ML1 = h.label_bank(lst, 'ML1')


def passes(n, keys=()):
    """Hold keys for n passes of the main loop."""
    ti.keys = set(keys)
    done = frames = 0
    while done < n:
        frames += 1
        if frames > 400 * n:
            raise RuntimeError('%d passes not reached with %s (pc %04X bank %d)' % (n, keys, ti.pc, ti.bank))
        for _ in range(5000):
            if (ti.pc, ti.bank) == ML1:
                done += 1
            ti.step()
        ti.vdp.frame_end()
    ti.keys = set()


def press(keys, down=20, up=80):
    ti.keys = set(keys)
    for _ in range(down):
        ti.run_frame()
    ti.keys = set()
    for _ in range(up):
        ti.run_frame()


press(['ENTER'], up=200)
press(['C'])
press(['ENTER'], up=10)
ti.run_until(L('ML1'), limit=3000000)
passes(2)
ok = True
on = ti.rb(0x28DA) == 0x72
passes(2, ['J1UP'])
on2 = ti.rb(0x28DA) == 0x72
print('joystick off until pushed up: %s, on after: %s' % (not on, on2))
ok &= (not on) and on2
passes(1)
moved = False
for d in ('J1RIGHT', 'J1LEFT', 'J1DOWN', 'J1UP'):
    cell = ti.rb(0x25E5)
    passes(3, [d])
    passes(2)
    if ti.rb(0x25E5) != cell:
        print('stick %s: player cell %02X -> %02X' % (d[2:].lower(), cell, ti.rb(0x25E5)))
        moved = True
        break
ok &= moved
passes(2, ['J1FIRE', 'J1UP'])
gun = ti.rb(0x25E4)
print('fire + up: gun direction %02X' % gun)
passes(2)
bullets = ti.rb(0x25EA)
passes(2, ['J1FIRE'])
passes(2)
after = ti.rb(0x25EA)
print('fire centered: bullets %d -> %d' % (bullets, after))
ok &= gun != 0 and after < bullets
sys.exit(0 if ok else 1)
