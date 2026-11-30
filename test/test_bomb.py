"""The placed bomb stays where it was put down. Starts a game carrying
the bomb (as after picking it up), puts it down (B), then walks away,
walks into a wall (the flash and the room drawn again), lists the
supplies (Return), and walks back; after each, the bomb's stamp must be
on the screen at the same tiles with the same pixels, and the game must
still have it placed in this room at that cell."""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h

lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
L = lambda n: h.label(lst, n)
SCRGRB = h.label_bank(lst, 'SCRGRB')
BOMB_SET, TIMER, ROOM, BROOM, BCELL, CELL = 0x25C4, 0x25E0, 0x25E2, 0x25F5, 0x25F6, 0x25E5
ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
ti.start()
ti.run_until(L('TITLE'))


def frames(n):
    for _ in range(n):
        ti.run_frame()


def press(keys, down=10, up=60):
    ti.keys = set(keys)
    frames(down)
    ti.keys = set()
    frames(up)


def bump(key):
    """Hold KEY until the player walks into a wall."""
    ti.keys = {key}
    for _ in range(300):
        for _ in range(5000):
            if (ti.pc, ti.bank) == SCRGRB:
                ti.keys = set()
                frames(200)
                return True
            ti.step()
        ti.vdp.frame_end()
    ti.keys = set()
    return False


def bomb_tiles():
    """The stamp tiles on screen: {name address: (name, pattern, colors)}."""
    v = ti.vdp.ram
    out = {}
    for a in range(0x1820, 0x1A80):
        n = v[a]
        if 160 <= n <= 231:
            out[a] = (n, bytes(v[n * 8:n * 8 + 8]), bytes(v[0x2000 + n * 8:0x2000 + n * 8 + 8]))
    return out


press(['ENTER'], 20, 200)
press(['C'], 20, 80)
press(['ENTER'], 20, 10)
ti.run_until(L('ML1'), limit=3000000)
frames(100)
ti.ram[BOMB_SET] = 0x80                          # carrying the bomb, 999 passes
ti.ram[TIMER], ti.ram[TIMER + 1] = 0xE7, 0x03
frames(30)
press(['B'])                                     # put it down
room, cell = ti.ram[ROOM], ti.ram[BCELL]
placed = bomb_tiles()
ok = ti.ram[BOMB_SET] == 0x01 and ti.ram[BROOM] == room and bool(placed)
print('put down in room %d at cell %d: %d stamp tiles %s' % (room, cell, len(placed), 'OK' if ok else 'WRONG'))


def check(what):
    global ok
    good = (ti.ram[BOMB_SET] == 0x01 and ti.ram[BROOM] == room and ti.ram[BCELL] == cell
            and bomb_tiles() == placed)
    ok &= good
    print('%-38s player at cell %2d: %s' % (what, ti.ram[CELL], 'the bomb is there' if good else 'WRONG'))


press(['A'])
press(['S'])
check('walked away')
check_bump = bump('A')
check('walked into a wall' if check_bump else 'no wall reached (WRONG)')
ok &= check_bump
press(['ENTER'], 10, 120)
check('listed the supplies (Return)')
press(['D'])
press(['S'])
check('walked back')
print('the placed bomb: %s' % ('OK' if ok else 'WRONG'))
sys.exit(0 if ok else 1)
