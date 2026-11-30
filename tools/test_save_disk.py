#!/usr/bin/env python3
"""A test saved game on a JS99er disk image (Greg, Nov 2026).

Starts the game's starting bunker (menu C) on the headless TI, saves it
(Esc), then changes the saved variables: the player in the level-2 room
with the most guards, carrying the dagger, the tool kit, a first aid kit
(3 uses) and the bomb (fuse 999), all five passes and 10 bullets. Packs
it (tools/pack.py) into the file the game writes to disk
(src/disk.asm: DSK1.BCW2DSAVE, INTERNAL FIXED 128: length, checksum, the
packed game) on a 90 KB single-sided disk image (V9T9 sector dump).

Put the image in JS99er's DSK1 and start the game: the menu shows
D) Resume game in progress.

usage: tools/test_save_disk.py [OUT.dsk] [--room HEX] [--cell N] [--no-toolkit]
                               [--no-guards] [--bomb-at ROOMHEX:CELL]
  (default BCW2D_99er/BCW_TEST.dsk; the room with the most guards on
  level 2; the level follows the room: 01h-18h 1, 19h-30h 2, 31h-3Fh 3.
  --no-toolkit: no tool kit, so 3 items as the game allows (dagger,
  first aid kit, bomb).
  --no-guards: no guards anywhere (the Fuehrer stays). --bomb-at: the
  bomb already set there instead of carried.
  BCW2D_99er/BCW_FINAL2.dsk: --room 2 --cell 58 --no-toolkit --no-guards
  --bomb-at 3C:63 (the bomb outside the bulletproof door in room 60, the
  player in room 2, one room up from room 1, the way out: walk down to
  win).
  BCW2D_99er/BCW_FINAL.dsk: --room 38 --no-toolkit, two rooms from the target room
  3Ch (38h -> 3Bh, 7 guards -> 3Ch), 1 guard; cell 36, the middle, where a new game starts, or the next
  free one)"""
import os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import pack
import tidisk

LST = os.path.join(ROOT, 'build', 'bcw2d.lst')
V = lambda off: 4 + off - 0x5C0           # a variable's place in the saved bunker (save_variables)
NUM_BOMBS, NUM_DAGGERS, TOOLKITS, AID_KITS, BOMB_SET = 0x5C0, 0x5C1, 0x5C2, 0x5C3, 0x5C4
BOMB_TIMER, ROOM_INDEX, PLAYER_CELL, BULLETS, LEVEL, PASSES = 0x5E0, 0x5E2, 0x5E5, 0x5EA, 0x5EB, 0x5F9


def saved_bunker():
    L = lambda n: h.label(LST, n)
    ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
    ti.start()
    ti.run_until(L('TITLE'))

    def press(keys, down=20, up=80):
        ti.keys = set(keys)
        for _ in range(down + up):
            ti.run_frame()
            if _ == down:
                ti.keys = set()
    press(['ENTER'], up=200)
    press(['C'])
    press(['ENTER'], up=10)
    ti.run_until(L('ML1'), limit=3000000)
    for _ in range(60):
        ti.run_frame()
    ti.keys = {'FCTN', '9'}
    ti.run_until(L('SVW'), limit=30000000)
    return bytearray(ti.ram[0xC000:0x10000])


def objects(s9, room):
    d = s9[room * 256:(room + 1) * 256]
    return [(d[0x80 + 16 * i], d[0x81 + 16 * i]) for i in range(8) if d[0x80 + 16 * i]]


def main():
    args = sys.argv[1:]
    out = os.path.join(ROOT, 'BCW2D_99er', 'BCW_TEST.dsk')
    room = cell = None
    if '--room' in args:
        i = args.index('--room'); room = int(args[i + 1], 16); del args[i:i + 2]
    toolkit = '--no-toolkit' not in args
    if not toolkit:
        args.remove('--no-toolkit')
    if '--cell' in args:
        i = args.index('--cell'); cell = int(args[i + 1]); del args[i:i + 2]
    noguards = '--no-guards' in args
    if noguards:
        args.remove('--no-guards')
    bomb_at = None
    if '--bomb-at' in args:
        i = args.index('--bomb-at')
        br, bc = args[i + 1].split(':')
        bomb_at = (int(br, 16), int(bc))
        del args[i:i + 2]
    if args:
        out = args[0]
    s9 = saved_bunker()
    if noguards:                                 # every guard gone (type 1xh), but the
        for r in range(1, 64):                   # Fuehrer (room 3Ch, slot 80h)
            for k in range(8):
                o = r * 256 + 0x80 + 16 * k
                if s9[o] & 0xF0 == 0x10 and not (r == 0x3C and k == 0):
                    s9[o:o + 16] = bytes(16)
    if room is None:                             # level 2: rooms 19h-30h
        room = max(range(0x19, 0x31), key=lambda r: sum(1 for t, _ in objects(s9, r) if t & 0xF0 == 0x10))
    taken = {c for _, c in objects(s9, room)}
    if cell is None:
        cell = next(c for c in list(range(36, 64)) + list(range(35, 8, -1)) if c not in taken)
    s9[V(ROOM_INDEX)] = room
    level = 1 if room < 0x19 else 2 if room < 0x31 else 3   # the floor (exits.asm L314A)
    s9[V(LEVEL)] = level
    s9[V(PLAYER_CELL)] = cell
    s9[V(NUM_DAGGERS)] = 0xFF
    s9[V(TOOLKITS)] = 0xFF if toolkit else 0
    s9[V(AID_KITS)] = 3
    s9[V(BOMB_SET)] = 0x80
    s9[V(BOMB_TIMER)], s9[V(BOMB_TIMER) + 1] = 0xE7, 0x03     # 999
    s9[V(NUM_BOMBS)] = 0                         # free item places (sub_72: 3 minus those carried)
    if bomb_at:                                  # the bomb already set (set_bomb):
        s9[V(BOMB_SET)] = 0x01                   # its room, cell and floor; the
        s9[V(0x5F5)], s9[V(0x5F6)] = bomb_at     # player carries 2 items, 1 place free
        s9[V(0x5F7)] = 1 if bomb_at[0] < 0x19 else 2 if bomb_at[0] < 0x31 else 3
        s9[V(0x5DF)] = 1
        s9[V(0x5DC)] = 0                         # (not gone off yet)
        s9[V(NUM_BOMBS)] = 1 if not toolkit else 0
    s9[V(PASSES)] = 0x1F
    s9[V(BULLETS)] = 10
    packed = pack.pack(bytes(s9))
    assert pack.unpack(packed) == bytes(s9)
    total = 0x0B0C + 0x0BB0 + 0x1000 + 0x0FD8
    assert len(packed) <= total, 'does not fit the save memory'
    stream = len(packed).to_bytes(2, 'big') + (sum(packed) & 0xFFFF).to_bytes(2, 'big') + packed
    stream = stream.ljust((len(stream) + 127) // 128 * 128, b'\0')
    records = [stream[i:i + 128] for i in range(0, len(stream), 128)]
    files = tidisk.read_image(open(out, 'rb').read()) if os.path.exists(out) else {}
    files['BCW2DSAVE'] = records                 # (an OPTIONZ already there stays)
    open(out, 'wb').write(tidisk.write_image(files, 'BCWTEST'))
    guards = [o for o in objects(s9, room) if o[0] & 0xF0 == 0x10]
    print('%s: room %d (%02Xh, level %d, %d guards), player at cell %d, packed %d bytes, %d records'
          % (out, room, room, level, len(guards), cell, len(packed), len(records)))
    return records, s9


if __name__ == '__main__':
    main()
