"""Walking into a wall: the flash (SCRGRB) garbles the tile screen, then
REFRSH undoes it (a second XOR, Nov 2026; before, it drew the room again). Everything must come back: the walls
and the stamps (doors and their bars, closets, desks with officers,
bodies), name for name and pattern for pattern, and the characters'
sprites.

Walks (tools/qa.py's key feeding) to room 2, which has the officer's
desk and doors, and into its walls; compares the room's tile rows and
the stamp patterns just before each flash with those just before the
next one (the room drawn again in between)."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import qa

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
SCRGRB = h.label_bank(lst, 'SCRGRB')
keys = '0 000d\n5 0061\n5 000d\n8 0071\n8 0077\n8 0077\n8 0077\n8 0077\n'
for k in ['0061', '0077', '0064', '0078', '0071', '0065', '0063', '007a'] * 3:
    keys += '25 %s\n' % k


def screen(ti):
    v = ti.vdp.ram
    names = bytes(v[0x1800 + 32:0x1800 + 20 * 32])
    pats = bytes(v[160 * 8:232 * 8]) + bytes(v[0x2000 + 160 * 8:0x2000 + 232 * 8])
    return names, pats, ti.rw(0xA204)          # (sprites in use)


results, last = [], {}


def at_scrgrb(run, bank):
    """At each flash: the screen now (the room drawn again after the
    last flash) against the screen just before the last flash."""
    if bank != SCRGRB[1]:
        return
    now = dict(screen=screen(run.ti), room=run.ti.rw(0xA200), frame=run.frame_no)
    if last and now['frame'] - last['frame'] <= 20:
        return                                  # the same flash undone (REFRSH's second XOR)
    if last and last['room'] == now['room'] and now['frame'] - last['frame'] > 60:
        results.append((now['room'], last['screen'], now['screen']))
    last.clear()
    last.update(now)


def each_frame(run, frame):
    run.frame_no = frame


class Events:
    def write(self, s):
        pass


run = qa.TIRun(keys, 3000, Events())
run.frame_no = 0
run.pc_hooks = {SCRGRB[0]: at_scrgrb}
run.frame_hook = each_frame
run.run()
ok = bool(results)
for room, (bn, bp, bs), (an, ap, as_) in results:
    same = bn == an and bp == ap and bs == as_ and as_ > 0
    ok &= same
    st = lambda n: sum(1 for b in n if 160 <= b <= 231)
    print('room %2d: %2d stamp tiles and %d sprites before the flash, %2d and %d after: %s' % (
        room, st(bn), bs, st(an), as_, 'all back' if same else 'DIFFERENT (%d names%s)' % (
            sum(1 for a, b in zip(bn, an) if a != b), ', stamp patterns differ' if bp != ap else '')))
print('%d wall bumps checked: %s' % (len(results), 'OK' if ok else 'WRONG'))
sys.exit(0 if ok else 1)
