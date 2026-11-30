#!/usr/bin/env python3
"""QA: play the same keys on the TI (the headless TI, tools/ti99harness.py)
and in the Rust port, and compare the whole game state at every keyboard
read; also write a readable event log of the TI game.

    python3 tools/qa.py [SEED ...]          # random walks (default 1)
    python3 tools/qa.py --keys FILE         # a key script ("wait hexkey" lines)
    options: --polls N (keyboard reads to play, default 4000)
             --passes HEX (the TI alone, starting with these passes)
             --perf (estimate the TI's CPU time per video frame; slower)

The scenarios in test/qa/: a guard asks for a pass in room 2 (level 1
needs pass 5; the test host's game starts with pass 4 only):
    wrong_pass.keys   show pass 4: the guard takes it, then the alarm
    bribe.keys        pay with money: "Heil !", 13 marks paid
    right_pass.keys   with --passes 18 (--polls 3990): "Heil !"
QA_ROWS=1 adds the four status rows to the event log when they change.

Output in build/qa/: NAME_events.log (what happens in the TI game),
NAME_lock.txt (the comparison: the first keyboard read where the TI and the
Rust port differ, and the variables that differ there), and a summary on
the screen. Needs a Rust compiler like test/record_traces.py."""
import os, random, subprocess, sys, json
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
sys.path.insert(0, os.path.join(ROOT, 'test'))
import ti99harness as h
import oracle, convert

QA = os.path.join(ROOT, 'build', 'qa')
LST = os.path.join(ROOT, 'build', 'bcw2d.lst')
CS_SIZE = 0x5B08
IGNORE = [(0x1457, 16)]                       # V1274-V1283 (screen bytes)
HOST = [(0x66, 2), (0x68, 2), (0x53FD, 6), (0x55FB, 1), (0x5AE8, 2), (0x5913, 12),
        (0x4E48, 1)]                          # (the Rust run is --quiet: sound off)
# keys a walk uses: moves, actions, aim, holster, use, first aid, the
# passes 1-5 and money
WALK_KEYS = ['0071', '0077', '0065', '0061', '0064', '007a', '0078', '0063', '0073'] * 3 + [
    '0020', '0020', '006c', '0069', '006f', '0070', '006b', '003b', '002c', '002e', '002f',
    '0068', '0068', '0075', '0066', '000d', '0031', '0032', '0033', '0034', '0035', '006d']

# the variables the event log follows (sym.rs offsets)
EVENT_FIELDS = [('room', 0x5E2), ('level', 0x5EB), ('cell', 0x5E5), ('passes', 0x5F9),
                ('pass shown', 0x3CCA), ('marks', 0x5EC), ('bullets', 0x5EA), ('aid kits', 0x5C3),
                ('bombs', 0x5C0), ('health', 0x600), ('gun', 0x5E4), ('alarm', 0x5F3),
                ('guard waiting', 0x5C6)]


def cycle_table():
    """(bank, address) -> (cycles, words) from the listing's cycle counts."""
    import re
    cyc, bank, prev = {}, 0, None
    for line in open(LST):
        b = re.search(r'\s+BANK\s+(\w+)', line)
        if b and not line.lstrip().startswith('*'):
            bank = 0 if b.group(1).upper() == 'ALL' else int(b.group(1))
        m = re.match(r'\s*\d{4}\s+([0-9A-F]{4})\s+[0-9A-F]{4}\s+(\d+)\s', line)
        if m:
            prev = (bank, int(m.group(1), 16))
            cyc[prev] = [int(m.group(2)), 1]
        elif prev:
            m2 = re.match(r'\s+[0-9A-F]{4}\s+[0-9A-F]{4}\s*$', line)
            if m2:
                cyc[prev][1] += 1
    return cyc


class Perf:
    """--perf: the CPU time of the TI game, estimated from the listing's
    cycle counts plus 4 wait-state cycles a word fetched outside the
    scratchpad and 4 for an operand: the busy cycles (not the wait for the
    next frame or tick) from one video frame's sprite update (FRMUPD) to
    the next. More than 50,000 (one NTSC frame at 3 MHz) means the real TI
    would miss video frames there; the misses are counted."""
    FRAME = 50000

    def __init__(self, run):
        self.run, self.ti = run, run.ti
        self.cyc = cycle_table()
        self.F = h.label(LST, 'FRMUPD')
        # the wait for the next video frame or PC tick (TTICK's and FRMW's
        # loops and the timer reads) is idle time, not counted
        t1, t6, tr = h.label(LST, 'TTK1'), h.label(LST, 'TTK6'), h.label(LST, 'TREAD')
        f1, f2 = h.label(LST, 'FW1'), h.label(LST, 'FW2')
        self.idle = set(range(t1, t6, 2)) | set(range(tr, tr + 16, 2)) | set(range(f1, f2, 2))
        self.gap = 0
        self.gaps, self.missed = [], 0
        self.missed_voice, self.voice, self.where = 0, False, []
        self.other = False
        self.voxbanks = (25, 26)
        orig = self.ti.step
        def step():
            ti = self.ti
            pc, bk = ti.pc, ti.bank
            if pc == self.F and (bk <= 5 or bk >= 36):
                if ti.rw(0xB0EC):                      # in the game's room (LIVE)
                    m = max(0, (self.gap - 1) // self.FRAME)
                    if self.other:
                        pass                            # a new game being set up
                    elif self.voice:
                        self.missed_voice += m
                    else:
                        self.gaps.append(self.gap)
                        self.missed += m
                        if m:
                            self.where.append((self.run.polls, self.gap))
                self.gap = 0
                self.voice = self.other = False
            if 0x8300 <= pc < 0x8400 and (18 <= bk <= 21 or 32 <= bk <= 35):
                self.other = True                       # a new bunker, the title picture
            if 0x8320 <= pc < 0x8350 and self.voxbanks[0] <= bk <= self.voxbanks[1]:
                self.voice = True                       # a voice playing (PLYRAM)
            if pc in self.idle and (bk <= 5 or bk >= 36):   # (shared code: in every code bank)
                orig()
                return
            c = self.cyc.get((0 if bk >= 36 else bk, pc)) or self.cyc.get((0, pc))
            self.gap += (c[0] + (4 * c[1] if not 0x8000 <= pc < 0x8400 else 0) + 4) if c else 20
            orig()
        self.ti.step = step

    def summary(self):
        g = sorted(self.gaps)
        if not g:
            return 'no video frames in a room'
        return ('%d video frames in a room: busy cycles between them median %d, 90%% %d, max %d '
                '(a frame is %d); frames missed %d (while a voice played: %d more, the CPU plays it)%s; '
                'the game\'s own counters: MISSED %d, LATE %d'
                % (len(g), g[len(g) // 2], g[int(len(g) * .9)], g[-1], self.FRAME, self.missed,
                   self.missed_voice,
                   '; the longest at keyboard reads ' + ', '.join('%d (%d cycles)' % w for w in
                                                              sorted(self.where, key=lambda w: -w[1])[:5])
                   if self.where else '',
                   self.ti.rw(0xB0E6), self.ti.rw(0xB0E8)))


def walk(seed, steps):
    r = random.Random(seed)
    lines = ['0 000d', '5 0061', '5 000d']
    lines += ['%d %s' % (r.randint(4, 14), r.choice(WALK_KEYS)) for _ in range(steps)]
    return '\n'.join(lines) + '\n'


def ranges():
    """The code-segment bytes compared: the TI's RAM copies (memmap.json),
    without the screen bytes and the PC-only fields."""
    mm = json.load(open(os.path.join(ROOT, 'build', 'memmap.json')))
    skip = set()
    for off, n in IGNORE + HOST:
        skip.update(range(off, off + n))
    out = []
    for off, n, addr in mm:
        start = None
        for i in range(off, off + n + 1):
            inside = i < off + n and i not in skip and i < CS_SIZE
            if inside and start is None:
                start = i
            if not inside and start is not None:
                out.append((start, i - start, addr + start - off))
                start = None
    return out


def fnv(data):
    v = 0xcbf29ce484222325
    for b in data:
        v ^= b
        v = (v * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF
    return v


def symbols():
    """code-segment offset -> variable name (sym.rs)."""
    names = {}
    for line in open(os.path.join(convert.RUST, 'src', 'game', 'sym.rs')):
        line = line.strip()
        if line.startswith('pub const ') and ': u16 = 0x' in line:
            n = line.split()[2].rstrip(':')
            names[int(line.split('0x')[1].rstrip(';'), 16)] = n
    return sorted(names.items())


def name_of(off, syms):
    best = None
    for o, n in syms:
        if o <= off:
            best = (o, n)
        else:
            break
    return '%s+%d' % (best[1], off - best[0]) if best and off != best[0] else (best[1] if best else '?')


def run_rust(exe, keys, polls, out):
    run = os.path.join(oracle.WORK, 'run')
    os.makedirs(run, exist_ok=True)
    for f in ('optiona.dat', 'optionc.dat'):
        oracle.shutil.copy(os.path.join(ROOT, 'data', f), run)
    open(os.path.join(run, 'keys.txt'), 'w').write(keys)
    if os.path.exists(out):
        os.remove(out)
    env = dict(os.environ, BCW_LOCK_OUT=out,
               BCW_LOCK_RANGES=';'.join('%d,%d' % (o, n) for o, n, _ in ranges()))
    subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                    '--max-polls', str(polls), '--quiet', '--nosb'], cwd=run, env=env,
                   capture_output=True)
    return [l.split() for l in open(out)] if os.path.exists(out) else []


def rust_dump(exe, keys, poll):
    run = os.path.join(oracle.WORK, 'run')
    open(os.path.join(run, 'keys.txt'), 'w').write(keys)
    p = os.path.join(QA, 'rust_dump.bin')
    subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                    '--max-polls', str(poll), '--dump-at', str(poll), '--dump', p,
                    '--quiet', '--nosb'], cwd=run, capture_output=True)
    return open(p, 'rb').read() if os.path.exists(p) else None


class TIRun:
    """The TI game, fed the script's keys at its keyboard reads the way the
    Rust port's test host feeds them."""

    def __init__(self, keys, polls, events):
        self.ti = h.TI99(h.load_banks(os.path.join(ROOT, 'build', 'BCW2DC.bin')))
        self.ti.start()
        self.ti.run_until(h.label(LST, 'BOOTED'))
        self.ti.ww(0xB0FE, 1)                   # QAMODE: the PC's waits (mainloop.asm NOALM)
        self.script = []
        for line in keys.splitlines():
            p = line.split()
            if len(p) == 2:
                self.script.append((int(p[0]), int(p[1], 16)))
        self.kbd, self.wait, self.polls, self.max = [], 0, 0, polls
        L = lambda n: h.label_bank(LST, n)
        self.P, self.G = L('INT16P'), L('INT16G')
        self.TITLE, self.LOC8, self.START = L('TITLE'), L('LOC8'), L('START')
        self.ML1 = L('ML1')
        self.in_title = False
        self.rng = ranges()
        self.log = []
        self.ev = events
        self.last = {}
        self.passes = None
        self.frame_hook = None                  # (run, frame) after each frame
        self.pc_hooks = {}                      # address: fn(run, bank), before it runs
        mm = json.load(open(os.path.join(ROOT, 'build', 'memmap.json')))
        self.addr = {}
        for _, off in EVENT_FIELDS:
            for o, n, a in mm:
                if o <= off < o + n:
                    self.addr[off] = a + off - o

    def state(self):
        ti = self.ti
        v = bytearray()
        for off, n, addr in self.rng:
            v += ti.ram[addr:addr + n]
        v += ti.ram[0xC000:0x10000]
        return v

    def queue(self):
        """The TI key queue holds what the test host's buffer holds."""
        ti = self.ti
        ti.ram[0xA20E] = 0
        ti.ram[0xA20F] = len(self.kbd)
        for i, k in enumerate(self.kbd[:15]):
            ti.ram[0xA210 + i] = k & 0xFF

    def poll(self, kind):
        self.polls += 1
        self.log.append((self.polls, kind, fnv(self.state())))
        if not self.kbd and self.script:
            w, k = self.script[0]
            if self.wait >= w:
                self.kbd.append(k)
                self.script.pop(0)
                self.wait = 0
            else:
                self.wait += 1

    def event(self, frame):
        ti = self.ti
        s = {}
        for name, off in EVENT_FIELDS:
            s[name] = ti.rb(self.addr[off])
        text = ''
        for r in range(4):
            row = bytes(ti.ram[0xAF60 + 40 * r:0xAF60 + 40 * (r + 1)]).decode('latin-1').strip()
            if row:
                text += ' | ' + row
        s['text'] = text.strip(' |')
        if os.environ.get('QA_ROWS') and s['text'] != self.last.get('text'):
            for r in range(4):
                self.ev.write('    row %d: %r\n' % (r, bytes(ti.ram[0xAF60 + 40 * r:0xAF60 + 40 * (r + 1)]).decode('latin-1')))
        guards = []
        for i in range(8):
            t = ti.rb(0x2717 + 16 * i)
            if t:
                guards.append('%02X@%d' % (t, ti.rb(0x2718 + 16 * i)))
        s['objects'] = ' '.join(guards)
        ch = ['%s %s' % (k, v) for k, v in s.items() if self.last.get(k) != v]
        if ch:
            self.ev.write('poll %d frame %d: %s\n' % (self.polls, frame, '; '.join(ch)))
        self.last = s

    def run(self, max_frames=400000):
        ti = self.ti
        for frame in range(max_frames):
            for _ in range(5000):
                at = (ti.pc, ti.bank)
                if at == self.TITLE:
                    self.in_title = True
                    self.ev.write('poll %d frame %d: title\n' % (self.polls, frame))
                elif at == self.LOC8:
                    self.in_title = False
                elif at == self.START:
                    self.kbd = []
                elif at == self.ML1:
                    if self.passes is not None and not self.last:
                        ti.ram[0x25F9] = self.passes    # --passes: the TI run only
                    self.event(frame)
                if self.pc_hooks and at[0] in self.pc_hooks:
                    self.pc_hooks[at[0]](self, at[1])
                if at == self.P:
                    self.poll('k1' if not self.in_title else 'd6')
                    self.queue()
                elif at == self.G:
                    if not self.in_title:            # (the title's read is one on the PC)
                        self.poll('k0')
                    if not self.kbd and self.script:
                        self.kbd.append(self.script.pop(0)[1])
                        self.wait = 0
                    if self.kbd:
                        self.queue()
                        self.kbd.pop(0)
                if self.polls >= self.max:
                    return
                ti.step()
            ti.vdp.frame_end()
            ti.keys = set()
            if self.frame_hook:
                self.frame_hook(self, frame)


def main():
    args = sys.argv[1:]
    polls = 4000
    if '--polls' in args:
        i = args.index('--polls'); polls = int(args[i + 1]); del args[i:i + 2]
    perf = '--perf' in args
    if perf:
        args.remove('--perf')
    passes = None
    if '--passes' in args:                     # the TI alone, with these passes
        i = args.index('--passes'); passes = int(args[i + 1], 16); del args[i:i + 2]
    runs = []
    if '--keys' in args:
        i = args.index('--keys'); f = args[i + 1]; del args[i:i + 2]
        runs.append((os.path.splitext(os.path.basename(f))[0], open(f).read()))
    for s in args or ([] if runs else ['1']):
        runs.append(('walk_%s' % s, walk(int(s), 3000)))
    os.makedirs(QA, exist_ok=True)
    from test_oracle import SPEC
    exe = os.path.join(oracle.WORK, 'target', 'release', 'bcw')
    if not os.path.exists(exe) or os.environ.get('QA_REBUILD'):
        exe = oracle.build(sorted(SPEC))
    syms = symbols()
    bad = 0
    for name, keys in runs:
        rust = run_rust(exe, keys, polls, os.path.join(QA, name + '_rust.txt'))
        with open(os.path.join(QA, name + '_events.log'), 'w') as ev:
            t = TIRun(keys, len(rust), ev)
            t.passes = passes
            pf = Perf(t) if perf else None
            t.run()
            if pf:
                ev.write('performance: %s\n' % pf.summary())
                print('%s performance: %s' % (name, pf.summary()))
        if passes is not None:
            print('%s: the TI alone (passes %02X), events in %s_events.log' % (name, passes, name))
            continue
        first = None
        for (p, k, hsh), r in zip(t.log, rust):
            if k == 'd6' and r[1] == 'd6':
                continue                        # the title: the TI resets the game first, the PC after
            if k != r[1] or hsh != int(r[2], 16):
                first = (p, k, r[1])
                break
        with open(os.path.join(QA, name + '_lock.txt'), 'w') as out:
            if first is None and len(t.log) >= len(rust):
                msg = '%s: %d keyboard reads, the TI and the Rust port agree at every one' % (name, len(rust))
                out.write(msg + '\n')
            else:
                bad += 1
                if first is None:
                    msg = '%s: the TI stopped after %d of %d keyboard reads' % (name, len(t.log), len(rust))
                    out.write(msg + '\n')
                else:
                    p = first[0]
                    msg = '%s: differ at keyboard read %d (TI %s, Rust %s)' % (name, p, first[1], first[2])
                    out.write(msg + '\n')
                    # the variables that differ there
                    snap = rust_dump(exe, keys, p)
                    t2 = TIRun(keys, p, open(os.devnull, 'w'))
                    t2.run()
                    if snap:
                        diffs = []
                        for off, n, addr in ranges():
                            for i in range(n):
                                if snap[off + i] != t2.ti.ram[addr + i]:
                                    diffs.append('%s (cs %04X): TI %02X, Rust %02X' % (
                                        name_of(off + i, syms), off + i, t2.ti.ram[addr + i], snap[off + i]))
                        bk = snap[CS_SIZE + 0x3000:CS_SIZE + 0x7000]
                        nb = sum(1 for i in range(0x4000) if bk[i] != t2.ti.ram[0xC000 + i])
                        if nb:
                            diffs.append('bunker: %d bytes differ' % nb)
                        out.write('\n'.join(diffs[:60]) + '\n')
        print(msg, flush=True)
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
