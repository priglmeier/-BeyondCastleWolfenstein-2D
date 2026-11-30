#!/usr/bin/env python3
"""The end of the game, played on the headless TI and in the Rust port
(Greg, Nov 2026).

For each bunker (C: OPTIONC.DAT, A: a new bunker from OPTIONA.DAT,
E: a custom bunker on DSK1.OPTIONZ) a game is saved on the TI with the
player in the level-3 room with the most guards on the way to room 60,
carrying the bomb, all five passes and 10 bullets (as
tools/test_save_disk.py does). Both machines resume it (menu D: the
TI from a pretend disk, the Rust port from savegame.bcw). A driver on
the TI then plays: through the guard rooms to room 60 (showing the
floor's pass when a guard asks for it), puts the bomb down beside the
bulletproof door, and walks the shortest way out to room 1. Its keys
are saved (build/qa/endgame_X.keys) and played again in the Rust port,
and the whole game state is compared at every keyboard read up to the
win. After the win the TI goes its own way (design.md: the bomb goes
off, the end picture, the telegram, the next skill level kept for a new
game), which is checked on the TI alone:

  - the bulletproof door is in room 60 and the bomb is set beside it
  - room 1 is reached and the game is won (resumeGame 3Ch)
  - the bomb goes off (the blast) before the end picture
  - the end picture, then the telegram (TOP SECRET ... PRESS ENTER)
  - Return: the title; Return: a new game at the next skill level
  - Esc, menu C: the skill level stays
  - --perf: the CPU time per video frame in each room (50,000 cycles is
    one frame), the frames missed

usage: test/test_endgame.py [C|A|E ...] [--perf] [--polls N] [--guards-only]
Output in build/qa/: endgame_X_lock.txt, endgame_X_events.log,
endgame_X.keys, endgame_X_*.png (the screens)."""
import os, sys, json, subprocess, shutil
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
sys.path.insert(0, os.path.join(ROOT, 'test'))
import ti99harness as h
import pack, oracle, qa

LST = os.path.join(ROOT, 'build', 'bcw2d.lst')
QA = os.path.join(ROOT, 'build', 'qa')
CART = os.path.join(ROOT, 'build', 'BCW2DC.bin')
L = lambda n: h.label(LST, n)
LB = lambda n: h.label_bank(LST, n)

# the pretend disk controller of test/test_disk.py (its classes only:
# the file runs its checks when imported)
_src = open(os.path.join(ROOT, 'test', 'test_disk.py')).read()
_ns = {'__file__': os.path.join(ROOT, 'test', 'test_disk.py')}
exec(compile(_src[:_src.index('\ndef press(')], 'test_disk.py', 'exec'), _ns)
DiskTI = _ns['DiskTI']

# the game's variables in TI memory (cs offset + >2000, build/memmap.json)
A = lambda off: 0x2000 + off
ROOM, MOVE, CELL, LEVEL = A(0x5E2), A(0x5E3), A(0x5E5), A(0x5EB)
BOMB_SET, BOMB_ROOM, BOMB_CELL, BOMB_GONE = A(0x5C4), A(0x5F5), A(0x5F6), A(0x5DC)
SKILL, RESUME, PASSES, KEYZ, WAITING = A(0x5FA), A(0x5FB), A(0x5F9), A(0x5FC), A(0x5C6)
DOOR, HEALTH, BULLETS = A(0x5D5), A(0x600), A(0x5EA)
BUF = A(0x697)                     # the room in play: 72 cells, exits at +49h, objects at +80h
WONGO = 0xB3FA
V = lambda off: 4 + off - 0x5C0    # a variable's place in the saved bunker
TARGET = 0x3C
KEY = {'up': 0x77, 'down': 0x78, 'left': 0x61, 'right': 0x64, 'stop': 0x73}
STEP = {'up': -8, 'down': 8, 'left': -1, 'right': 1}
SKILLS = ['Resistance fighter', 'Allied intelligence agent', 'Top secret operative',
          'Master saboteur', 'Elite strike force spy']


def screen_rows(ti):
    nt = 0x1800
    return [''.join(chr(b - 32) if 64 <= b < 160 else ' ' for b in ti.vdp.ram[nt + 32 * r:nt + 32 * r + 32]).rstrip()
            for r in range(24)]


def shot(ti, name):
    p = os.path.join(QA, name)
    h.save_png(ti.vdp.render(), p)
    return p


# ------------------------------------------------------------ the saved game
def press(ti, keys, down=20, up=80):
    ti.keys = set(keys)
    for _ in range(down):
        ti.run_frame()
    ti.keys = set()
    for _ in range(up):
        ti.run_frame()


def new_game(choice, files):
    """Start a new game with menu C, A or E on the TI and save it (Esc);
    returns the saved bunker (the PC's savegame.bcw)."""
    ti = DiskTI(dict(files))
    ti.start()
    ti.run_until(L('TITLE'), limit=60000000)
    press(ti, ['ENTER'], up=200)
    press(ti, [choice])
    press(ti, ['ENTER'], up=10)
    ti.run_until(L('ML1'), limit=30000000)
    for _ in range(60):
        ti.run_frame()
    ti.keys = {'FCTN', '9'}
    ti.run_until(LB('SVW')[0], limit=60000000, bank=LB('SVW')[1] or None)
    return bytearray(ti.ram[0xC000:0x10000])


def objects(s9, room):
    d = s9[room * 256:(room + 1) * 256]
    return [(d[0x80 + 16 * i], d[0x81 + 16 * i]) for i in range(8) if d[0x80 + 16 * i]]


def used(s9):
    return [r for r in range(1, 64) if any(s9[r * 256:r * 256 + 0x48])]


def exits(s9, r):
    return dict(zip(('L', 'R', 'U', 'D', 'X'), s9[r * 256 + 0x49:r * 256 + 0x4E]))


def room_path(s9, a, b):
    from collections import deque
    ok = set(used(s9))
    prev, q = {a: None}, deque([a])
    while q:
        r = q.popleft()
        for d, n in exits(s9, r).items():
            if n in ok and n not in prev:
                prev[n] = (r, d)
                q.append(n)
    if b not in prev:
        return None
    path, r = [], b
    while prev[r]:
        path.append((prev[r][0], prev[r][1], r))
        r = prev[r][0]
    return path[::-1]


def place(s9):
    """The player two rooms before room 60, in the level-3 room with the
    most guards on the shortest way there (as BCW_FINAL.dsk), with the
    bomb, the dagger, a first aid kit, all passes and 10 bullets."""
    entry = None
    for r in used(s9):
        p = room_path(s9, r, TARGET)
        if p and len(p) == 2:
            g = sum(1 for t, _ in objects(s9, r) if t & 0xF0 == 0x10)
            g += sum(1 for t, _ in objects(s9, p[0][2]) if t & 0xF0 == 0x10)
            if entry is None or g > entry[0]:
                entry = (g, r)
    if entry is None:
        return None
    room = entry[1]
    taken = set()
    for t, c in objects(s9, room):
        taken |= {c, c + 8, c - 8}
    cell = next(c for c in list(range(36, 64)) + list(range(35, 8, -1)) if c not in taken)
    s9[V(0x5E2)] = room
    s9[V(0x5EB)] = 1 if room < 0x19 else 2 if room < 0x31 else 3
    s9[V(0x5E5)] = cell
    s9[V(0x5C1)] = 0xFF                    # the dagger
    s9[V(0x5C2)] = 0                       # no tool kit: 3 items, as the game allows
    s9[V(0x5C3)] = 3                       # a first aid kit
    s9[V(0x5C4)] = 0x80                    # the bomb, carried
    s9[V(0x5E0)], s9[V(0x5E1)] = 0xE7, 0x03   # fuse 999
    s9[V(0x5C0)] = 0
    s9[V(0x5F9)] = 0x1F                    # all five passes
    s9[V(0x5EA)] = 10
    return room


def disk_records(s9):
    packed = pack.pack(bytes(s9))
    stream = len(packed).to_bytes(2, 'big') + (sum(packed) & 0xFFFF).to_bytes(2, 'big') + packed
    stream = stream.ljust((len(stream) + 127) // 128 * 128, b'\0')
    return [stream[i:i + 128] for i in range(0, len(stream), 128)]


# ------------------------------------------------------------ the driver
class Driver:
    """Chooses the next key at a keyboard read, from what the TI's memory
    shows: the room's walls and objects, the player's cell and room."""

    def __init__(self, ti, log):
        self.ti, self.log = ti, log
        self.pressed = None          # the direction last pressed
        self.last_cell, self.still = None, 0
        self.asked = None            # the guard asking, answered
        self.bombed_at = None
        self.blocked = set()         # (room, cell, dir) found blocked
        self.note = ''
        self.bwait = 0               # polls to wait after B
        self.come = 0                # polls to walk up to a guard ("Come here !")
        self.hold = 0                # polls to stand still (a guard's "Stop !")
        self.text = ''
        self.room = None

    def r(self, a):
        return self.ti.ram[a]

    def room_cells(self):
        return bytes(self.ti.ram[BUF:BUF + 72])

    def room_objects(self):
        o = []
        for i in range(8):
            t, c = self.r(BUF + 0x80 + 16 * i), self.r(BUF + 0x81 + 16 * i)
            if t and c < 72:
                o.append((t, c))
        return o

    def free(self, p, objs):
        """The player (2 cells tall) can stand with his top in cell p
        (guards move: planned through, waited for)."""
        if not 0 <= p < 64:
            return False
        for t, c in objs:
            k = t & 0xF0
            if k in (0x10, 0x30, 0x40):      # guard, alarm box, body
                continue
            cells = {c, c + 8}
            if k == 0x50 and c % 8 < 7:      # an officer at his desk: wide (not past the edge)
                cells |= {c + 1, c + 9}
            if cells & {p, p + 8}:
                return False
        return True

    def can(self, cells, p, d):
        rm = self.r(ROOM)
        if (rm, p, d) in self.blocked:
            return False
        a, b = cells[p], cells[p + 8] if p + 8 < 72 else 0xFF
        n = p + STEP[d]
        if 0 <= n < 64 and (cells[n] & 8 or cells[n + 8] & 4):
            return False                     # no wall between his top and lower half
        if 0 <= n < 64 and {n, n + 8} - {p, p + 8} and any(
                cells[x] & 0x60 for x in {n, n + 8} - {p, p + 8} if x < 72):
            return False                     # a door's cells (20h, 40h): the door closing
        if d == 'left':
            return p % 8 > 0 and not (a & 1 or b & 1)
        if d == 'right':
            return p % 8 < 7 and not (a & 2 or b & 2)
        if d == 'up':
            return p >= 8 and not a & 4
        if d == 'down':
            return p < 56 and not b & 8
        return False

    def plan(self, goal_ok, objs):
        """Shortest way (left/right/up/down) from the player's cell to a
        cell where goal_ok(cell) is true."""
        from collections import deque
        cells = self.room_cells()
        start = self.r(CELL)
        prev, q = {start: None}, deque([start])
        while q:
            p = q.popleft()
            if goal_ok(p):
                path = []
                while prev[p]:
                    path.append(prev[p][1])
                    p = prev[p][0]
                return path[::-1]
            for d in ('left', 'right', 'up', 'down'):
                n = p + STEP[d]
                if n not in prev and self.can(cells, p, d) and self.free(n, objs):
                    prev[n] = (p, d)
                    q.append(n)
        return None

    def exit_goal(self, d):
        cells = self.room_cells()
        if d == 'L':
            return (lambda p: p % 8 == 0 and not (cells[p] & 1 or cells[p + 8] & 1)), 'left'
        if d == 'R':
            return (lambda p: p % 8 == 7 and not (cells[p] & 2 or cells[p + 8] & 2)), 'right'
        if d == 'U':
            return (lambda p: p < 8 and not cells[p] & 4), 'up'
        if d == 'D':
            return (lambda p: 56 <= p < 64 and not cells[p + 8] & 8), 'down'
        door = self.r(DOOR)
        return (lambda p: p in (door, door + 1)), 'stop'

    def go(self, d):
        if d != self.pressed:
            self.pressed = d
            return KEY[d]
        return None

    def exit_near(self):
        """The way out of this room is 8 steps or fewer (then the player
        leaves rather than walking up to a guard who calls)."""
        ti = self.ti
        goal = TARGET if self.r(BOMB_SET) & 0x80 else 1
        rp = room_path(bytes(ti.ram[0xC000:0x10000]), self.r(ROOM), goal)
        if not rp:
            return False
        ok, _ = self.exit_goal(rp[0][1])
        path = self.plan(ok, self.room_objects())
        return path is not None and len(path) <= 8

    def decide(self):
        ti = self.ti
        rm, cell = self.r(ROOM), self.r(CELL)
        if self.r(RESUME) == TARGET:
            return None
        if rm != self.room:                      # a new room: the game has stopped the player
            self.room, self.blocked, self.pressed = rm, set(), None
        text = ' | '.join(bytes(ti.ram[0xAF60 + 40 * i:0xAF60 + 40 * i + 40]).decode('latin-1').strip()
                          for i in range(4))
        if text != self.text:
            self.text = text
            if 'Come here !' in text:            # a guard: walk up to him
                self.come = 300
                self.hold = 0
                self.log('room %d: "Come here !": the player walks up to the guard' % rm)
            elif 'Stop !' in text:               # a guard: stand still
                self.come = 0
                self.hold = 40
                self.log('room %d: "Stop !": the player stands still' % rm)
                self.pressed = None
                return self.go('stop')
        # a guard asks for a pass: show the floor's
        w = self.r(WAITING)
        if w and self.asked != w:
            self.asked = w
            need = self.r(KEYZ + self.r(LEVEL) - 1)
            for n, bit in enumerate((1, 2, 4, 8, 16)):
                if need & bit:
                    self.log('room %d: a guard asks for a pass: pass %d' % (rm, n + 1))
                    self.pressed = 'stop'
                    self.hold = 30
                    return 0x31 + n
        if not w:
            self.asked = None
        if w:
            self.come = 0
        if self.come and not w and not self.exit_near():
            self.come -= 1
            objs = self.room_objects()
            # beside a guard or an officer at his desk (who also calls)
            near = set()
            for t_, c in objs:
                k = t_ & 0xF0
                if k == 0x10:
                    near |= {c - 1, c + 1}
                elif k == 0x50:
                    for x in (c, c + 8) + ((c + 1, c + 9) if c % 8 < 7 else ()):
                        near |= {x - 1, x + 1, x - 8, x + 8, x - 9, x - 7, x + 7, x + 9}
            near = {p for p in near if 0 <= p < 64} | {p - 8 for p in near if 8 <= p < 72}
            path = self.plan(lambda p: p in near, objs)
            if path:
                return self.go(path[0])
            if path == [] and self.pressed != 'stop':
                return self.go('stop')
            return None
        if w or self.hold:
            self.hold = max(0, self.hold - 1)
            if self.pressed != 'stop':
                return self.go('stop')
            return None
        if cell == self.last_cell:
            self.still += 1
        else:
            self.still, self.last_cell = 0, cell
        on_door = cell in (self.r(DOOR), self.r(DOOR) + 1)
        if self.still > (3 if on_door else 8) and self.pressed not in (None, 'stop'):
            self.pressed, self.still = None, 0   # not walking: press again
        objs = self.room_objects()
        bomb = self.r(BOMB_SET)
        # in room 60 with the bomb: beside the bulletproof door
        if self.bwait:
            self.bwait -= 1
            if bomb & 0x80:
                return None
        if rm == TARGET and bomb & 0x80:
            doors = [c for t, c in objs if t & 0xF0 == 0x60]
            if not doors:                        # (no door: anywhere in the room)
                self.note = 'no bulletproof door in room 60'
                if self.pressed != 'stop':
                    return self.go('stop')
                if self.still >= 4 and self.bwait == 0:
                    self.bwait, self.bombed_at, self.pressed = 30, cell, None
                    self.log('room 60: the bomb set at cell %d (no bulletproof door)' % cell)
                    return 0x62
                return None
            # the player (top and lower cell) beside the door's cell
            side = {doors[0] - 1, doors[0] + 1, doors[0] + 7, doors[0] + 9}
            spots = side | {c - 8 for c in side}
            path = self.plan(lambda p: p in spots, objs)
            if path is None:
                self.note = 'no way to the bulletproof door'
                return None
            if not path:
                if self.pressed != 'stop':
                    return self.go('stop')
                if self.still >= 4 and self.bwait == 0:
                    self.bwait = 30                  # (B again would pick it up)
                    self.bombed_at = cell
                    self.pressed = None
                    self.log('room 60: the bomb set at cell %d, beside the bulletproof door at cell %d'
                             % (cell, doors[0]))
                    return 0x62                      # b
                return None
            return self.go(path[0])
        # where to: room 60 with the bomb, else room 1
        goal = TARGET if bomb & 0x80 else 1
        s9 = bytes(ti.ram[0xC000:0x10000])
        rp = room_path(s9, rm, goal)
        if not rp:
            self.note = 'no way from room %d to room %d' % (rm, goal)
            return None
        # (the room in play: its exits from the buffer)
        d = rp[0][1]
        ok, way = self.exit_goal(d)
        path = self.plan(ok, objs)
        if path is None:
            self.note = 'room %d: no way to the %s exit' % (rm, d)
            self.blocked = set()
            return self.go('stop')
        self.note = ''
        if path:
            if self.still > 30 and self.pressed not in (None, 'stop'):
                self.blocked.add((rm, cell, self.pressed))   # a step that does not go: around it
                self.pressed, self.still = None, 0
                return self.go('stop')
            return self.go(path[0])
        if way == 'stop':                                  # at the exit door: wait for it to open
            return self.go('stop')
        if self.still > 12:
            self.pressed = None
            self.still = 0
        return self.go(way)


class Run(qa.TIRun):
    def state(self):
        ti = self.ti
        v = bytearray()
        for off, n, addr in self.rng:
            v += ti.ram[addr:addr + n]
        v += ti.ram[0xC000:0x10000]
        return v

    """qa.TIRun on a TI with the pretend disk, the driver choosing keys
    when the script is used up."""

    def __init__(self, keys, polls, events, files, drive, perf=False):
        self.files = files
        orig = h.TI99
        h.TI99 = lambda banks: DiskTI(dict(files))
        try:
            super().__init__(keys, polls, events)
        finally:
            h.TI99 = orig
        self.drive = drive
        self.driver = Driver(self.ti, lambda s: events.write('poll %d: %s\n' % (self.polls, s)))
        self.recorded = []
        self.rng = lock_ranges()
        self.bot_wait = 0
        self.win_poll = None
        self.live_poll = None
        self.on_poll = None

    def poll(self, kind):
        self.polls += 1
        self.log.append((self.polls, kind, qa.fnv(self.state())))
        if self.live_poll is None and self.ti.rw(0xB0EC) and not self.in_title:
            self.live_poll = self.polls
        if self.win_poll is None and self.ti.ram[RESUME] == TARGET:
            self.win_poll = self.polls
        if self.on_poll:
            self.on_poll(self, kind)
        if not self.kbd and self.script:
            w, k = self.script[0]
            if self.wait >= w:
                self.kbd.append(k)
                self.recorded.append((self.wait, k))
                self.script.pop(0)
                self.wait = 0
            else:
                self.wait += 1
        elif not self.kbd and self.drive and self.ti.rw(0xB0EC) and not self.in_title and self.bot_wait >= 4:
            # (4 reads apart at least: the game's getakey throws away
            # keys typed ahead, as the PC's does)
            k = self.driver.decide()
            if k is not None:
                self.kbd.append(k)
                self.recorded.append((self.bot_wait, k))
                self.bot_wait = 0
            else:
                self.bot_wait += 1
        elif not self.kbd and self.drive:
            self.bot_wait += 1


class RoomPerf(qa.Perf):
    """qa.Perf, the frames counted per room."""

    def __init__(self, run):
        super().__init__(run)
        self.by_room = {}
        self.frames = {}              # room: busy cycles of each frame, 30 frames after entering
        self.cur, self.since = None, 0
        inner = self.ti.step
        F = self.F

        def step():
            ti = self.ti
            if ti.pc == F and (ti.bank <= 5 or ti.bank >= 36) and ti.rw(0xB0EC):
                if not self.other and not self.voice:
                    rm = ti.ram[ROOM]
                    m = max(0, (self.gap - 1) // self.FRAME)
                    s = self.by_room.setdefault(rm, [0, 0, 0, 0])   # frames, missed, max, guards
                    s[0] += 1
                    s[1] += m
                    s[2] = max(s[2], self.gap)
                    s[3] = max(s[3], sum(1 for i in range(8)
                                         if ti.ram[BUF + 0x80 + 16 * i] & 0xF0 == 0x10))
                    if rm != self.cur:
                        self.cur, self.since = rm, 0
                    self.since += 1
                    if self.since > 30:
                        self.frames.setdefault(rm, []).append(self.gap)
            inner()
        self.ti.step = step


# SPEAKER_DELAY (cs 4E47): a speaker click's length only. With more than 2
# guards in the room the TI's guard footsteps are silent (guardturn.asm,
# Greg, Nov 2026), so it is not set to 2 there as on the PC.
SOUND_ONLY = [(0x4E47, 1), (0x4E49, 2)]   # SPEAKER_DELAY, CLICK_SOUND (the footstep sample)


def lock_ranges():
    out = []
    for o, n, a in qa.ranges():
        cut = [i for i in range(o, o + n) if any(so <= i < so + sn for so, sn in SOUND_ONLY)]
        if not cut:
            out.append((o, n, a))
            continue
        i = o
        while i < o + n:
            if i in cut:
                i += 1
                continue
            j = i
            while j < o + n and j not in cut:
                j += 1
            out.append((i, j - i, a + i - o))
            i = j
    return out


def rust_run(exe, keys, polls, out, s9, optionz=None):
    run = os.path.join(oracle.WORK, 'run_' + os.path.basename(out).replace('_rust.txt', ''))
    shutil.rmtree(run, ignore_errors=True)
    os.makedirs(run)
    for f in ('optiona.dat', 'optionc.dat'):
        shutil.copy(os.path.join(ROOT, 'data', f), run)
    open(os.path.join(run, 'savegame.bcw'), 'wb').write(bytes(s9))
    if optionz:
        open(os.path.join(run, 'optionz.dat'), 'wb').write(optionz)
    open(os.path.join(run, 'keys.txt'), 'w').write(keys)
    if os.path.exists(out):
        os.remove(out)
    env = dict(os.environ, BCW_LOCK_OUT=out,
               BCW_LOCK_RANGES=';'.join('%d,%d' % (o, n) for o, n, _ in lock_ranges()))
    subprocess.run([exe, '--test-script', 'keys.txt', '--log', 'log.txt', '--dir', '.',
                    '--max-polls', str(polls), '--quiet', '--nosb'], cwd=run, env=env,
                   capture_output=True)
    return [l.split() for l in open(out)] if os.path.exists(out) else []


def custom_bunker():
    """A bunker from the BCW Editor's generator (OPTIONZ), or None."""
    p = os.path.join(ROOT, 'build', 'qa', 'OPTIONZ.DAT')
    return open(p, 'rb').read() if os.path.exists(p) else None


GUARDS_ONLY = False
results = []
def check(what, good, detail=''):
    results.append((what, bool(good)))
    print('   %-62s %s%s' % (what, 'OK' if good else 'WRONG', ('  (' + detail + ')') if detail else ''),
          flush=True)
    return good


def compare(t, upto, exe, keys, s9, optionz, name):
    """The Rust port with the same keys: the whole state at every keyboard
    read before read number upto."""
    rust = rust_run(exe, keys, upto, os.path.join(QA, name + '_rust.txt'), s9, optionz)
    first = None
    for (p, k, hsh), r in zip(t.log[:upto - 1], rust):
        if k == 'd6' and r[1] == 'd6':
            continue
        if p < t.live_poll:                     # the title and menu: the TI reads the
            if k != r[1]:                       # whole save from the disk only for D
                first = (p, k, r[1])            # (design.md), the PC at start-up
                break
            continue
        if k != r[1] or hsh != int(r[2], 16):
            first = (p, k, r[1])
            break
    n = min(len(rust), upto - 1)
    good = first is None and n == upto - 1
    msg = ('the TI and the Rust port agree at all %d keyboard reads in play' % (n - t.live_poll + 1) if good
           else 'differ at keyboard read %s' % (first[0] if first else len(rust)))
    open(os.path.join(QA, name + '_lock.txt'), 'w').write(msg + '\n')
    return good, msg


def play(name, s9, files, perf, polls, stop_when_set=False):
    files = dict(files)
    files['DSK1.BCW2DSAVE'] = disk_records(s9)
    head = '0 000d\n5 0064\n5 000d\n'          # title: Return, menu D, Return
    ev = open(os.path.join(QA, name + '_events.log'), 'w')
    t = Run(head, polls, ev, files, drive=True)
    t.ev = ev
    t.set_poll = None

    def watch(run, kind):
        ti = run.ti
        if run.set_poll is None and ti.ram[BOMB_SET] == 1 and ti.ram[ROOM] == TARGET:
            run.set_poll = run.polls
            for _ in range(2):
                ti.run_frame()
            shot(ti, name + '_1_bomb.png')
            if stop_when_set:
                run.max = run.polls + 20
    t.on_poll = watch
    pf = RoomPerf(t) if perf else None
    t.run()
    if t.driver.note:
        ev.write('driver: %s\n' % t.driver.note)
    keys = ''.join('%d %04x\n' % (w, k) for w, k in t.recorded)
    open(os.path.join(QA, name + '.keys'), 'w').write(keys)
    if pf:
        ev.write('performance: %s\n' % pf.summary())
        for rm, (n, m, mx, gd) in sorted(pf.by_room.items()):
            f = sorted(pf.frames.get(rm, [0]))
            miss = sum(max(0, (x - 1) // 50000) for x in f)
            line = ('room %2d: %d guards at most, %4d video frames; after the first 30 (the room drawn): '
                    'busy cycles median %d, 90%% %d, max %d (a frame is 50000), frames missed %d of %d'
                    % (rm, gd, n, f[len(f) // 2], f[int(len(f) * .9)], f[-1], miss, len(f)))
            print('   perf ' + line, flush=True)
            ev.write('performance ' + line + '\n')
        print('   perf all: ' + pf.summary(), flush=True)
    return t, keys


def one(choice, exe, perf, polls):
    print('\nBunker %s' % {'C': 'C (OPTIONC.DAT)', 'A': 'A (a new bunker from OPTIONA.DAT)',
                           'E': 'E (a custom bunker, DSK1.OPTIONZ)'}[choice], flush=True)
    files = {}
    optionz = None
    if choice == 'E':
        optionz = custom_bunker()
        if optionz is None:
            check('a custom bunker (build/qa/OPTIONZ.DAT)', False, 'none')
            return
        files['DSK1.OPTIONZ'] = [optionz[i:i + 128] for i in range(0, len(optionz), 128)]
    s9 = new_game(choice, files)
    room = place(s9)
    if not check('room 60 is reachable', room is not None):
        return
    rp = room_path(s9, room, TARGET)
    g = lambda r: sum(1 for t, _ in objects(s9, r) if t & 0xF0 == 0x10)
    print('   start: room %d (%d guards), then room %d (%d guards), then room 60; skill %s'
          % (room, g(room), rp[0][2], g(rp[0][2]), SKILLS[s9[V(0x5FA)]]), flush=True)
    doors = [c for t, c in objects(s9, TARGET) if t & 0xF0 == 0x60]
    check('room 60 has the bulletproof door', doors, 'cell %d' % doors[0] if doors else 'none')
    fuehrer = [c for t, c in objects(s9, TARGET) if t & 0xF0 == 0x10]
    check('room 60 has the Fuehrer', fuehrer)
    skill0 = s9[V(0x5FA)]
    # 1. with the guards: through the guard rooms, the bomb set
    name = 'endgame_%s_guards' % choice
    t, keys = play(name, s9, files, perf, polls, stop_when_set=True)
    check('with the guards: through rooms %d and %d, the bomb set in room 60' % (room, rp[0][2]),
          t.set_poll is not None and t.driver.bombed_at is not None,
          'cell %s, beside the door at %s' % (t.driver.bombed_at, doors[0] if doors else '-')
          if t.set_poll else t.driver.note or 'not by read %d' % t.polls)
    if t.set_poll:
        good, msg = compare(t, t.set_poll, exe, keys, s9, optionz, name)
        check('the TI matches the Rust port (whole state, every key read)', good, msg)
    if GUARDS_ONLY:
        return
    # 2. no guards but the Fuehrer: the bomb, the way out, the win
    s9b = bytearray(s9)
    for r in range(1, 64):
        for k in range(8):
            o = r * 256 + 0x80 + 16 * k
            if s9b[o] & 0xF0 == 0x10 and (r != TARGET or not doors):
                s9b[o:o + 16] = bytes(16)
    name = 'endgame_%s' % choice
    t, keys = play(name, s9b, files, False, polls)
    ti, ev = t.ti, t.ev
    check('the bomb set beside the bulletproof door', t.set_poll is not None,
          'cell %s' % t.driver.bombed_at if t.set_poll else t.driver.note)
    check('room 1 reached: won (resumeGame 3Ch)', t.win_poll is not None,
          'keyboard read %s' % t.win_poll if t.win_poll else t.driver.note or 'not by read %d' % t.polls)
    if t.win_poll is None:
        ev.close()
        return
    good, msg = compare(t, t.win_poll, exe, keys, s9b, optionz, name)
    check('the TI matches the Rust port to the win (every key read)', good, msg)
    after_win(t, name, skill0, s9b)
    ev.close()


def after_win(t, name, skill0, s9):
    """After the win, the TI alone (design.md). The game here was resumed
    from a save, so the end picture is left out (PICON: bitmap mode needs
    the save's video memory); test/test_win.py checks the picture, the
    menu and every skill level with no game saved."""
    ti, ev = t.ti, t.ev
    ev.write('the win at keyboard read %d\n' % t.win_poll)
    t.drive = False
    t.on_poll = None
    seen = []
    labs = {LB(n)[0]: n for n in ('BLAST', 'PICON', 'PICWT', 'EG1', 'EG3')}
    inner = ti.step

    def step():
        n = labs.get(ti.pc)
        if n and (not seen or seen[-1] != n):
            seen.append(n)
        inner()
    ti.step = step
    try:
        ti.run_until(LB('EG3')[0], limit=80000000)
    except RuntimeError as e:
        check('the telegram', False, str(e))
        return
    for _ in range(10):
        ti.run_frame()
    shot(ti, name + '_2_telegram.png')
    ev.write('after the win: %s\n' % ' '.join(seen))
    check('a game saved: no end picture (design.md), the telegram', 'PICWT' not in seen and 'EG3' in seen,
          ' > '.join(seen))
    new = min(skill0 + 1, 4)
    check('the next skill level kept for the next game (WONGO)', ti.rw(WONGO) == 0xA500 + new,
          '%04X: %s' % (ti.rw(WONGO), SKILLS[ti.rw(WONGO) & 0xFF] if ti.rw(WONGO) >> 8 == 0xA5 else '-'))


def main():
    args = sys.argv[1:]
    perf = '--perf' in args
    if perf:
        args.remove('--perf')
    global GUARDS_ONLY
    GUARDS_ONLY = '--guards-only' in args
    if GUARDS_ONLY:
        args.remove('--guards-only')
    polls = 6000
    if '--polls' in args:
        i = args.index('--polls'); polls = int(args[i + 1]); del args[i:i + 2]
    os.makedirs(QA, exist_ok=True)
    from test_oracle import SPEC
    exe = os.path.join(oracle.WORK, 'target', 'release', 'bcw')
    if not os.path.exists(exe):
        exe = oracle.build(sorted(SPEC))
    for c in args or ['C', 'A', 'E']:
        one(c.upper(), exe, perf, polls)
    bad = [w for w, g in results if not g]
    print('\n%d checks, %d wrong' % (len(results), len(bad)))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
