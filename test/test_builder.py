#!/usr/bin/env python3
"""Build a new bunker (menu option A) in the Rust port and on the TI from
the same starting state, and compare the results byte for byte.

The Rust port runs a key script (Return at the title, then A and Return at
the menu) and dumps its state just before and just after the bunker is
built. The TI harness loads the "before" state into RAM, runs LOC347, and
the result must match the "after" state."""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import ti99harness as h
import convert

CS_SIZE, DS_SIZE = 0x5B08, 0x7004
RUN = os.path.join(ROOT, 'build', 'rustrun')


def rust_dumps(keys, before, after):
    os.makedirs(RUN, exist_ok=True)
    for f in ('optiona.dat', 'optionc.dat'):
        dst = os.path.join(RUN, f)
        if not os.path.exists(dst):
            open(dst, 'wb').write(open(os.path.join(ROOT, 'data', f), 'rb').read())
    open(os.path.join(RUN, 'keys.txt'), 'w').write(keys)
    exe = os.path.join(convert.RUST, 'bin', 'linux-x86_64', 'bcw')
    out = []
    for n in (before, after):
        path = os.path.join(RUN, 'state_%d.bin' % n)
        subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                        '--max-polls', str(n), '--dump-at', str(n), '--dump', path, '--quiet'],
                       cwd=RUN, check=True, capture_output=True)
        d = open(path, 'rb').read()
        out.append((d[:CS_SIZE], d[CS_SIZE:CS_SIZE + DS_SIZE]))
    return out


def ti_call(ti, lst, name):
    halt = h.label(lst, 'HALT')
    ti.setreg(11, halt)
    ti.pc = h.label(lst, name)
    return ti.run_until(halt)


def find_build(keys):
    """The keyboard polls just before and just after the bunker is built."""
    exe = os.path.join(convert.RUST, 'bin', 'linux-x86_64', 'bcw')
    open(os.path.join(RUN, 'keys.txt'), 'w').write(keys)
    subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                    '--max-polls', '400', '--quiet'], cwd=RUN, check=True, capture_output=True)
    # the build happens at the poll that delivers the last Return; find it by
    # looking for the first poll whose startKey is 0 again after a CR
    for n in range(2, 400):
        (c0, d0), (c1, d1) = rust_dumps(keys, n, n + 1)
        if c0[0x5DB] == 0x0D and c1[0x5DB] == 0 and d0[0x3000:0x7000] != d1[0x3000:0x7000]:
            return (c0, d0), (c1, d1)
    raise RuntimeError('no bunker build found')


def main():
    os.makedirs(RUN, exist_ok=True)
    failed = 0
    for wait in (5, 23, 61):
        keys = '0 000d\n5 0061\n%d 000d\n' % wait
        print('menu wait %d polls:' % wait)
        failed += check(*find_build(keys))
    sys.exit(1 if failed else 0)


def check(before, after):
    (cs0, ds0), (cs1, ds1) = before, after
    lst = os.path.join(ROOT, 'build', 'bcw2d.lst')
    ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
    ti.start()
    ti.run_until(h.label(lst, 'BOOTED'))
    ti.ram[0x2000:0x4000] = cs0[:0x2000]
    ti.ram[0xC000:0x10000] = ds0[0x3000:0x7000]
    n = ti_call(ti, lst, 'LOC347')
    got_bunker = bytes(ti.ram[0xC000:0x10000])
    want_bunker = bytes(ds1[0x3000:0x7000])
    bad = [i for i in range(0x4000) if got_bunker[i] != want_bunker[i]]
    print('  rndPtr before %04X, builder: %d instructions' % (cs0[0x876] | (cs0[0x877] << 8), n))
    print('  bunker: %s (%d of 16384 bytes differ)' % ('OK' if not bad else 'MISMATCH', len(bad)))
    for i in bad[:12]:
        print('  room %02X byte %02X: TI %02X, Rust %02X' % (i >> 8, i & 0xFF, got_bunker[i], want_bunker[i]))
    rnd_ti = ti.ram[0x2876] | (ti.ram[0x2877] << 8)
    rnd_rust = cs1[0x876] | (cs1[0x877] << 8)
    print('  rndPtr after: TI %04X, Rust %04X %s' % (rnd_ti, rnd_rust, 'OK' if rnd_ti == rnd_rust else 'MISMATCH'))
    # variables the builder sets (the game start after it may change others)
    for name, off, size in (('keyz/passez', 0x5FC, 3), ('startKey', 0x5DB, 1)):
        t, r = bytes(ti.ram[0x2000 + off:0x2000 + off + size]), cs1[off:off + size]
        print('  %s: TI %s, Rust %s %s' % (name, t.hex(), r.hex(), 'OK' if t == r else 'MISMATCH'))
    return 1 if bad or rnd_ti != rnd_rust else 0


if __name__ == '__main__':
    main()
