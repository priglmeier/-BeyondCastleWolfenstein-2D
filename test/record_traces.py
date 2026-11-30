#!/usr/bin/env python3
"""Record calls in the Rust port during random walks and check every
translated TI routine against them (tools/oracle.py, test/test_oracle.py).

Needs a Rust compiler (cargo) on the PATH or in ~/rust/usr/bin. The Rust
port is copied and built in ~/bcw-oracle; traces are kept there too
(about 15 MB each)."""
import os, random, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'test'))
from test_oracle import SPEC

WORK = os.path.expanduser('~/bcw-oracle/traces')
# moves (q w e a d z x c, s = stop) and actions: space (search), l (fire),
# aim (i o p k ; , . /), h (holster), u (use), f (first aid), Return
WALK_KEYS = ['0071', '0077', '0065', '0061', '0064', '007a', '0078', '0063', '0073'] * 3 + [
    '0020', '0020', '006c', '0069', '006f', '0070', '006b', '003b', '002c', '002e', '002f',
    '0068', '0075', '0066', '000d']


def walk(seed, steps):
    """Return at the title, A and Return at the menu, then random moves."""
    r = random.Random(seed)
    lines = ['0 000d', '5 0061', '5 000d']
    lines += ['%d %s' % (r.randint(4, 14), r.choice(WALK_KEYS)) for _ in range(steps)]
    return '\n'.join(lines) + '\n'


def main():
    """Scenarios: demo, walk_1985, walk_42, walk_1941, direct (default: all);
    toolkeys (the tool kit and the keys) only when asked for.
    direct_rec and direct_test are the two halves of direct (record, check),
    for when one command may run only a few minutes."""
    os.makedirs(WORK, exist_ok=True)
    wanted = sys.argv[1:] or ['demo', 'walk_1985', 'walk_42', 'walk_1941', 'direct']
    failed = 0
    if 'toolkeys' in wanted:
        failed += toolkeys()
        if wanted == ['toolkeys']:
            sys.exit(1 if failed else 0)
    runs = [('demo', '')] + [('walk_%d' % s, walk(s, 900)) for s in (1985, 42, 1941)]
    for name, script in runs:
        if name not in wanted:
            continue
        keys = os.path.join(WORK, name + '.txt')
        open(keys, 'w').write(script)     # no keys: the attract-mode demo plays
        trace = os.path.join(WORK, name + '.bin')
        print(name + ':', flush=True)
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'oracle.py'), '--keys', keys,
                        '--polls', '9000', '--out', trace, '--max', '12'] + sorted(SPEC), check=True)
        failed += subprocess.run([sys.executable, os.path.join(ROOT, 'test', 'test_oracle.py'),
                                  trace]).returncode
    trace = os.path.join(WORK, 'direct.bin')
    if 'direct_test' in wanted:
        failed += subprocess.run([sys.executable, os.path.join(ROOT, 'test', 'test_oracle.py'), trace]).returncode
    if 'direct' not in wanted and 'direct_rec' not in wanted:
        sys.exit(1 if failed else 0)
    # direct calls from saved states: reaches routines the games rarely do
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import oracle
    exe = oracle.build(sorted(SPEC))
    dumps = []
    for name in ('demo', 'walk_1985', 'walk_42'):
        dumps += oracle.dump_states(exe, os.path.join(WORK, name + '.txt'), (400, 1800, 3500),
                                    os.path.join(WORK, 'state_' + name))
    trace = os.path.join(WORK, 'direct.bin')
    # routines whose inputs the direct calls cannot set realistically
    # (put_gfx: SI must be a picture number, not a slot)
    # (print_msg, locate_and_print: BL must be a message number)
    # (sub_28, vc82: SI must be an officer's desk)
    # (sub_105, sub_106: the Rust port loops forever when no cell is free)
    direct = sorted(n for n in SPEC if n not in ('put_gfx', 'print_msg', 'locate_and_print',
                                                 'sub_135',
                                                 'sub_28', 'vd0b', 'loc_124', 'sub_22', 'vd1e', 'v1ed2', 'vc82',
                                                 'sub_105', 'sub_106',
                                                 'main_loop_iter', 'kybd_joystick'))
    oracle.record_direct(exe, direct, dumps, trace, 2)
    print('direct calls from %d saved states:' % len(dumps), flush=True)
    if 'direct_rec' in wanted:
        sys.exit(0)
    failed += subprocess.run([sys.executable, os.path.join(ROOT, 'test', 'test_oracle.py'), trace]).returncode
    sys.exit(1 if failed else 0)


def toolkeys():
    """The tool kit (Ctrl-T, ctrlKey 1Ah) and the keys (Ctrl-K, 1Bh): direct
    calls from saved states with and without them, at locked closets and
    alarm boxes, and check_key with the two key codes (the TI sends them for
    CTRL+T or FCTN+T and CTRL+K or FCTN+K). Uses the saved states that
    'direct' leaves in ~/bcw-oracle/traces (runs direct_rec first if none)."""
    import glob
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import oracle
    dumps = sorted(glob.glob(os.path.join(WORK, 'state_*.bin')))
    if not dumps:
        subprocess.run([sys.executable, __file__, 'demo', 'walk_1985', 'walk_42', 'direct_rec'], check=True)
        dumps = sorted(glob.glob(os.path.join(WORK, 'state_*.bin')))
    exe = oracle.build(sorted(SPEC))
    door = ['unlock_door', 'force_open_door', 'loc_174']
    # TOOLKITS 5C2, NUM_KEYS 5C5, DOOR_OPEN_ATTEMPTS 5DD, CTRL_KEY 64D (word), V18D2 1AB5
    cases = [('tool kit, Ctrl-T', door, '5C2=FF;5C5=00;5DD=00;64D=1A;64E=00;1AB5=00', None),
             ('no tool kit, Ctrl-T', door, '5C2=00;5C5=00;5DD=00;64D=1A;64E=00;1AB5=00', None),
             ('keys, Ctrl-K', door, '5C2=00;5C5=FF;5DD=00;64D=1B;64E=00;1AB5=00', None),
             ('no keys, Ctrl-K', door, '5C2=00;5C5=00;5DD=00;64D=1B;64E=00;1AB5=00', None),
             ('check_key, Ctrl-T', ['check_key'], '', '14'),
             ('check_key, Ctrl-K', ['check_key'], '', '0B')]
    failed = 0
    for i, (what, names, poke, al) in enumerate(cases):
        trace = os.path.join(WORK, 'toolkeys_%d.bin' % i)
        extra = {'BCW_FUZZ_POKE': poke, 'BCW_FUZZ_LOCKED': '1'}
        if al:
            extra['BCW_FUZZ_AL'] = al
        oracle.record_direct(exe, names, dumps, trace, 4, seed=1985 + i, extra=extra)
        print('%s (%d saved states):' % (what, len(dumps)), flush=True)
        failed += subprocess.run([sys.executable, os.path.join(ROOT, 'test', 'test_oracle.py'),
                                  trace]).returncode
    return failed


if __name__ == '__main__':
    main()
