#!/usr/bin/env python3
"""The win and the skill levels, on the headless TI (Greg, Nov 2026).

A new game (menu C, A or E; no game saved, so the end picture shows) is
started at each skill level. The bomb is then marked as set in room 60
(bomb set, room 3Ch, not gone off), the player walks out of room 1 to
room 2 and back in: the game is won (exits.asm L314C, resumeGame 3Ch).
test/test_endgame.py plays the whole way (the guard rooms, the bomb by
the bulletproof door, the walk out); this test checks what follows:

  - the bomb goes off first (BLAST: the crash sound and screen flash)
  - the end picture (PICON), then the telegram (WINTEL, until Return)
  - the skill level goes up by one, and stays at the fifth
  - Return at the title: a new game at once at the new level (WONNEW)
  - Esc, the title, Return: the menu shows the new level's name
  - menu C: the same level

usage: test/test_win.py [C|A|E ...] [--levels 0,1,2,3,4]
Screens in build/qa/win_X_N_*.png (X the bunker, N the starting level)."""
import os, sys, io
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'test'))
import test_endgame as T

SK = T.SKILLS
ok_all = []


def check(what, good, detail=''):
    ok_all.append(bool(good))
    print('   %-58s %s%s' % (what, 'OK' if good else 'WRONG', ('  (' + detail + ')') if detail else ''), flush=True)


def menu_text(ti):
    """The menu's rows as text (the font's patterns: 32 + pattern)."""
    return [r for r in T.screen_rows(ti) if r.strip()]


def one(choice, level, files):
    name = 'win_%s_%d' % (choice, level)
    print('\nBunker %s, starting at level %d (%s)' % (choice, level + 1, SK[level]), flush=True)
    ev = open(os.path.join(T.QA, name + '_events.log'), 'w')
    head = '0 000d\n5 %04x\n5 000d\n' % (0x60 + ord(choice) - 0x40 + 0x00) if False else \
           '0 000d\n5 %04x\n5 000d\n' % ord(choice.lower())
    t = T.Run(head, 3000, ev, files, drive=False)
    st = {'poked': False, 'up': False, 'down': False}
    L = T.LB

    def hook(run, kind):
        ti = run.ti
        if not st['poked'] and run.live_poll:
            # the bomb set in room 60 (set_bomb's variables), the level chosen
            ti.ram[T.SKILL] = level
            ti.ram[T.BOMB_SET] = 1
            ti.ram[T.BOMB_ROOM], ti.ram[T.BOMB_CELL] = 0x3C, 63
            ti.ram[0x25F7], ti.ram[0x25DF], ti.ram[T.BOMB_GONE] = 3, 1, 0
            ti.ram[0x25E0], ti.ram[0x25E1] = 0xE7, 0x03      # fuse 999
            st['poked'] = True
            st['bunker'] = bytes(ti.ram[0xC100:0x10000])
            run.script += [(10, 0x77)]                   # up, out to room 2
        elif st['poked'] and not st['down'] and ti.ram[T.ROOM] == 2:
            st['down'] = True
            run.script += [(6, 0x73), (6, 0x78)]         # stop, down: back into room 1
        if run.win_poll and 'stop' not in st:
            st['stop'] = True
            run.max = run.polls
    # the labels passed, in order (the blast, the picture, the telegram)
    seen_l = []
    labs = {L(n)[0]: n for n in ('ENDGM', 'BLAST', 'PICON', 'PICWT', 'EG1', 'EG3')}
    inner = t.ti.step

    def step():
        n = labs.get(t.ti.pc)
        if n and (not seen_l or seen_l[-1] != n):
            seen_l.append(n)
        inner()
    t.ti.step = step
    t.on_poll = hook
    t.run(max_frames=60000)
    ti = t.ti
    check('room 1 entered with the bomb set in room 60: won', t.win_poll is not None,
          'keyboard read %s' % t.win_poll)
    if not t.win_poll:
        return
    for _ in range(4):
        ti.run_frame()
    T.shot(ti, name + '_1_end_picture.png')
    ev.write('after the win: %s\n' % ' '.join(seen_l))
    order = [n for n in seen_l if n in ('BLAST', 'PICON', 'PICWT')]
    last = order[-3:]                            # (the title picture came first, at start-up)
    check('the bomb goes off (BLAST) before the end picture', last == ['BLAST', 'PICON', 'PICWT'],
          ' > '.join(last))
    img = ti.vdp.render()
    check('the end picture shows (waiting for Return)', seen_l[-1:] == ['PICWT'] and
          sum(1 for r in img for v in r if v) > 5000)
    # Return: the telegram, waiting for Return (EG3)
    t.script = [(0, 0x0D)]
    t.max = t.polls + 30
    t.run(max_frames=3000)
    eg3 = L('EG3')
    ti.run_until(eg3[0], limit=80000000)
    for _ in range(10):
        ti.run_frame()
    T.shot(ti, name + '_2_telegram.png')
    new = min(level + 1, 4)
    check('the skill level after the win', ti.ram[T.SKILL] == new and ti.rw(T.WONGO) == 0xA500 + new,
          '%s -> %s (WONGO %04X)' % (SK[level], SK[ti.ram[T.SKILL]], ti.rw(T.WONGO)))
    # Return: the title; Return: a new game at once
    t.script = [(0, 0x0D), (40, 0x0D)]
    t.max = t.polls + 1500
    t.live_poll = None
    seen = {}

    def started(run, kind):
        if 'game' not in seen and run.ti.rw(0xB0EC) and not run.in_title:
            seen['game'] = (run.ti.ram[T.SKILL], run.ti.ram[T.ROOM], bytes(run.ti.ram[0xC100:0x10000]))
            run.max = run.polls + 20
    t.on_poll = started
    t.run(max_frames=40000)
    T.shot(ti, name + '_3_next_game.png')
    g = seen.get('game')
    check('Return, Return: a new game at once in room 1', g and g[1] == 1)
    check('the new game is at the new level', g and g[0] == new, SK[g[0]] if g else '-')
    if g:
        nb = sum(1 for a, b in zip(g[2], st['bunker']) if a != b)
        ev.write('the new game\'s bunker: %d of %d bytes differ from the one won\n' % (nb, len(g[2])))
        check('the new game has a new bunker (WONNEW)', nb > 0, '%d bytes differ' % nb)
    # Esc (saved), Space: the title, Return: the menu. A key typed while
    # the game empties its key buffer (getakey) is lost, as on the PC:
    # each key is pressed again until it has done its work.
    t.on_poll = None

    def press_until(key, done, tries=8, wait=12):
        for _ in range(tries):
            t.kbd = []
            t.script = [(wait, key)]
            t.max = t.polls + wait + 40
            t.run(max_frames=6000)
            if done():
                return True
        return False
    saved = press_until(0x1B, lambda: ti.ram[T.ROOM] != 1 or t.in_title or 'saved' in ' '.join(T.screen_rows(ti)).lower()
                        or not ti.rw(0xB0EC))
    title = press_until(0x20, lambda: t.in_title, tries=10)
    for _ in range(40):
        ti.run_frame()
    menu = press_until(0x0D, lambda: any(SK[new] in r or 'Select' in r for r in menu_text(ti)), tries=6, wait=20)
    for _ in range(40):
        ti.run_frame()
    rows = menu_text(ti)
    T.shot(ti, name + '_4_menu.png')
    ev.write('Esc %s, title %s, menu %s: %s\n' % (saved, title, menu, ' / '.join(rows)))
    check('Esc, the title, Return: the menu shows the new level', any(SK[new] in r for r in rows),
          rows[0].strip() if rows else '-')
    before = ti.ram[T.SKILL]
    press_until(0x63, lambda: True, tries=1, wait=5)
    press_until(0x0D, lambda: ti.rw(0xB0EC) and not t.in_title and ti.ram[T.ROOM] == 1, tries=6, wait=10)
    for _ in range(30):
        ti.run_frame()
    T.shot(ti, name + '_5_menu_C_game.png')
    check('menu C: a game at the same level', ti.ram[T.SKILL] == new and ti.rw(0xB0EC),
          SK[ti.ram[T.SKILL]])
    ev.close()


def main():
    args = sys.argv[1:]
    levels = [0, 1, 2, 3, 4]
    if '--levels' in args:
        i = args.index('--levels'); levels = [int(x) for x in args[i + 1].split(',')]; del args[i:i + 2]
    os.makedirs(T.QA, exist_ok=True)
    for c in args or ['C', 'A', 'E']:
        c = c.upper()
        files = {}
        if c == 'E':
            z = T.custom_bunker()
            files['DSK1.OPTIONZ'] = [z[i:i + 128] for i in range(0, len(z), 128)]
        for lv in levels:
            one(c, lv, files)
    print('\n%d checks, %d wrong' % (len(ok_all), ok_all.count(False)))
    sys.exit(0 if all(ok_all) else 1)


if __name__ == '__main__':
    main()
