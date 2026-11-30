#!/usr/bin/env python3
"""Page through all 64 rooms with the N key and check each name table
against the Python reference, first for the start-up bunker, then for a
new bunker built with the A key (menu option A). Saves
build/bunker_rooms.png and build/bunker_new_rooms.png (all rooms) and
build/milestone2.png (the start room, 3 frames)."""
import os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import convert

bunker = open(os.path.join(ROOT, 'build', 'bunker.bin'), 'rb').read()
ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
ti.start()
FRAME = h.label(os.path.join(ROOT, 'build', 'bcw2d.lst'), 'FRAME')
boot = ti.run_until(h.label(os.path.join(ROOT, 'build', 'bcw2d.lst'), 'BOOTED'))
ti.pc = FRAME                 # the room browser (the cartridge goes on to the title)
ti.run_until(FRAME)
print('start-up: %d instructions' % boot)
ti.run_frame()
start = ti.rw(0xA200)
from PIL import Image
strip = Image.new('RGB', (256 * 3 + 16, 192), (40, 40, 40))
for i in range(3):
    strip.paste(h.to_png(ti.vdp.render()), (i * 264, 0))
    ti.run_frame()
strip.resize((strip.width * 3, 576), Image.NEAREST).save(os.path.join(ROOT, 'build', 'milestone2.png'))

def page_all(bunker, path):
    """Step through the 64 rooms with N, checking each one; returns mismatches."""
    global worst
    start = ti.rw(0xA200)
    sheet = Image.new('RGB', (8 * 260, 8 * 196), (40, 40, 40))
    bad = 0
    for n in range(64):
        room = (start + n) % 64
        assert ti.rw(0xA200) == room, 'room %d expected, got %d' % (room, ti.rw(0xA200))
        ref = bytes(convert.name_table(list(bunker[room * 256:room * 256 + 72])))
        got = bytes(ti.vdp.ram[0x1800:0x1800 + 768])
        if got[32:] != ref[32:]:          # (tile row 0: the pass icons)
            bad += 1
            print('room %d: name table differs' % room)
        sheet.paste(h.to_png(ti.vdp.render()), ((room % 8) * 260, (room // 8) * 196))
        ti.keys = {'N'}
        while ti.rw(0xA200) == room:
            ti.step()
        ti.keys = set()
        worst = max(worst, ti.run_until(FRAME))
        ti.run_frame()
    sheet.save(path)
    return bad


worst = 0
bad = page_all(bunker, os.path.join(ROOT, 'build', 'bunker_rooms.png'))
print('start-up bunker: %d of 64 rooms match the reference' % (64 - bad))
ti.keys = {'A'}
while ti.rw(0x2000 + 0x5DB) == 0:
    ti.step()
ti.keys = set()
cost = ti.run_until(FRAME)
print('new bunker (A key): %d instructions' % cost)
ti.run_frame()
new = bytes(ti.ram[0xC000:0x10000])
bad2 = page_all(new, os.path.join(ROOT, 'build', 'bunker_new_rooms.png'))
print('new bunker: %d of 64 rooms match the reference' % (64 - bad2))
print('room change: up to %d instructions' % worst)
bad += bad2
sys.exit(1 if bad else 0)
