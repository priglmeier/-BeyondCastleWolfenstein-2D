#!/usr/bin/env python3
"""Headless TI-99/4A test harness for Beyond Castle Wolfenstein 2D.

Runs a bank-switched cartridge without console ROMs: a TMS9900 CPU, the
TMS9918A video chip (Graphics II and sprites), 32 KB RAM, and cartridge
banks selected by writing to >6000 + 2n. Execution starts at the first
program in the cartridge header. Screenshots show one frame exactly as the
video chip would draw it, including the 4-sprites-per-line limit.

usage: ti99harness.py CART.bin [--frames N] [--shot out.png] [--strip N]
"""
import argparse, sys

PALETTE = [(0, 0, 0), (0, 0, 0), (33, 200, 66), (94, 220, 120),
           (84, 85, 237), (125, 118, 252), (212, 82, 77), (66, 235, 245),
           (252, 85, 84), (255, 121, 120), (212, 193, 84), (230, 206, 128),
           (33, 176, 59), (201, 91, 186), (204, 204, 204), (255, 255, 255)]

ST_LGT, ST_AGT, ST_EQ, ST_C, ST_OV, ST_OP = 0x8000, 0x4000, 0x2000, 0x1000, 0x0800, 0x0400


class VDP:
    def __init__(self):
        self.ram = bytearray(0x4000)
        self.reg = [0] * 8
        self.addr = 0
        self.latch = None
        self.status = 0
        self.readbuf = 0

    def write_addr(self, b):
        if self.latch is None:
            self.latch = b
            return
        lo, self.latch = self.latch, None
        if b & 0x80:
            self.reg[b & 7] = lo
        else:
            self.addr = ((b & 0x3F) << 8) | lo
            if not b & 0x40:
                self.readbuf = self.ram[self.addr]
                self.addr = (self.addr + 1) & 0x3FFF

    def write_data(self, b):
        self.latch = None
        self.ram[self.addr] = b
        self.addr = (self.addr + 1) & 0x3FFF

    def read_data(self):
        self.latch = None
        v = self.readbuf
        self.readbuf = self.ram[self.addr]
        self.addr = (self.addr + 1) & 0x3FFF
        return v

    def frame_end(self):
        """A video frame drawn: the frame flag, and the fifth-sprite flag
        with the number of the first sprite dropped on a crowded line"""
        self.status |= 0x80
        r = self.reg
        if self.status & 0x40 or not r[1] & 0x40:
            return
        sa = (r[5] & 0x7F) * 0x80
        h = (16 if r[1] & 2 else 8) * (2 if r[1] & 1 else 1)
        ys = []
        for i in range(32):
            y = self.ram[sa + 4 * i]
            if y == 0xD0:
                break
            ys.append(y + 1 if y < 0xE1 else y - 255)
        for line in range(192):
            n = 0
            for i, y in enumerate(ys):
                if y <= line < y + h:
                    n += 1
                    if n == 5:
                        self.status = (self.status & 0xA0) | 0x40 | i
                        return

    def read_status(self):
        self.latch = None
        v = self.status
        self.status &= 0x1F
        return v

    def render(self):
        """Return a 256x192 list of palette indexes (0 = backdrop)."""
        r = self.reg
        back = r[7] & 15
        nt = (r[2] & 15) * 0x400
        pg = (r[4] & 4) * 0x800
        ct = (r[3] & 0x80) * 0x40
        pmask = ((r[4] & 3) << 8) | 0xFF
        cmask = ((r[3] & 0x7F) << 3) | 7
        img = [[back] * 256 for _ in range(192)]
        bitmap = r[0] & 2
        for ty in range(24):
            third = (ty // 8) * 256
            for tx in range(32):
                name = self.ram[nt + ty * 32 + tx]
                for row in range(8):
                    if bitmap:
                        idx = (third + name)
                        p = self.ram[pg + ((idx & pmask) * 8) + row]
                        c = self.ram[ct + ((idx & cmask) * 8) + row]
                    else:
                        p = self.ram[(r[4] & 7) * 0x800 + name * 8 + row]
                        c = self.ram[(r[3]) * 0x40 + name // 8]
                    fg, bg = c >> 4, c & 15
                    line = img[ty * 8 + row]
                    for bit in range(8):
                        col = fg if p & (0x80 >> bit) else bg
                        line[tx * 8 + bit] = col if col else back
        if not r[1] & 0x40:
            return [[back] * 256 for _ in range(192)]
        # sprites
        sa = (r[5] & 0x7F) * 0x80
        sp = (r[6] & 7) * 0x800
        size = 16 if r[1] & 2 else 8
        mag = 2 if r[1] & 1 else 1
        sprites = []
        for i in range(32):
            y = self.ram[sa + i * 4]
            if y == 0xD0:
                break
            x = self.ram[sa + i * 4 + 1]
            pat = self.ram[sa + i * 4 + 2]
            ec = self.ram[sa + i * 4 + 3]
            if ec & 0x80:
                x -= 32
            y = y + 1 if y < 0xE1 else y - 255
            if size == 16:
                pat &= 0xFC
            sprites.append((y, x, pat, ec & 15))
        drawn = [[False] * 256 for _ in range(192)]
        # the real TMS9918A's bug (as JS99er emulates it): in bitmap mode
        # with fewer than three pattern tables (VR4 & 3 != 3), sprites 8-31
        # are looked for on the line masked to the tables' thirds, so
        # top-third sprites show again lower down (Greg's TI, Dec 2026)
        bug = bitmap and (r[4] & 3) != 3
        mask = ((r[4] & 3) << 6) | 0x3F
        for line in range(192):
            count = 0
            for i, (y, x, pat, color) in enumerate(sprites):
                h = size * mag
                if bug and i >= 8:
                    if y <= (line & mask) < y + h:
                        ly = line & mask
                    elif 64 <= line < 128 and y <= line < y + h:
                        ly = line
                    else:
                        continue
                elif not (y <= line < y + h):
                    continue
                else:
                    ly = line
                count += 1
                if count > 4:
                    self.status |= 0x40
                    break
                if color == 0:
                    continue
                row = (ly - y) // mag
                for px in range(size * mag):
                    sx = x + px
                    if not 0 <= sx < 256 or drawn[line][sx]:
                        continue
                    col = px // mag
                    if size == 16:
                        b = self.ram[sp + pat * 8 + (16 if col >= 8 else 0) + row]
                    else:
                        b = self.ram[sp + pat * 8 + row]
                    if b & (0x80 >> (col & 7)):
                        img[line][sx] = color
                        drawn[line][sx] = True
        return img


class TI99:
    def __init__(self, banks):
        self.banks = banks
        self.bank = 0
        self.ram = bytearray(0x10000)  # low RAM, scratchpad, high RAM
        self.vdp = VDP()
        self.pc = 0
        self.wp = 0x8300
        self.st = 0
        self.icount = 0
        self.cru = {}
        self.keys = set()
        self.sound = []                # bytes written to the sound chip
        self.t_load, self.t_start = 0, 0   # TMS9901 timer (clock mode, CRU 1-14)

    # ---- memory
    def rb(self, a):
        a &= 0xFFFF
        if 0x6000 <= a < 0x8000:
            bank = self.banks[self.bank % len(self.banks)]
            return bank[a - 0x6000] if a - 0x6000 < len(bank) else 0
        if 0x8000 <= a < 0x8400:
            return self.ram[0x8300 | (a & 0xFF)]
        if 0x8800 <= a < 0x8C00:
            if a & 2:
                return self.vdp.read_status() if not a & 1 else 0
            return self.vdp.read_data() if not a & 1 else 0
        if 0x2000 <= a < 0x4000 or a >= 0xA000:
            return self.ram[a]
        return 0

    def wb(self, a, v):
        a &= 0xFFFF
        v &= 0xFF
        if 0x6000 <= a < 0x8000:
            self.bank = (a >> 1) & 0x3F
            return
        if 0x8000 <= a < 0x8400:
            self.ram[0x8300 | (a & 0xFF)] = v
            return
        if 0x8400 <= a < 0x8800:
            self.sound.append(v)
            return
        if 0x8C00 <= a < 0x9000:
            if a & 1:
                return
            if a & 2:
                self.vdp.write_addr(v)
            else:
                self.vdp.write_data(v)
            return
        if 0x2000 <= a < 0x4000 or a >= 0xA000:
            self.ram[a] = v

    def rw(self, a):
        a &= 0xFFFE
        if 0x8000 <= a < 0x8400 or 0x2000 <= a < 0x4000 or a >= 0xA000 or 0x6000 <= a < 0x8000:
            return (self.rb(a) << 8) | self.rb(a + 1)
        return self.rb(a) << 8

    def ww(self, a, v):
        a &= 0xFFFE
        if 0x6000 <= a < 0x8000:
            self.wb(a, v >> 8)
            return
        self.wb(a, v >> 8)
        if not (0x8400 <= a < 0xA000):
            self.wb(a + 1, v & 0xFF)

    def reg(self, n):
        return self.rw(self.wp + 2 * n)

    def setreg(self, n, v):
        self.ww(self.wp + 2 * n, v & 0xFFFF)

    def fetch(self):
        v = self.rw(self.pc)
        self.pc = (self.pc + 2) & 0xFFFF
        return v

    # ---- addressing
    def ea(self, t, r, byte):
        if t == 0:
            return ('r', self.wp + 2 * r)
        if t == 1:
            return ('m', self.reg(r))
        if t == 2:
            disp = self.fetch()
            return ('m', (disp + (self.reg(r) if r else 0)) & 0xFFFF)
        a = self.reg(r)
        self.setreg(r, a + (1 if byte else 2))
        return ('m', a)

    def get(self, ea, byte):
        kind, a = ea
        if byte:
            if kind == 'r':
                return self.rb(a)
            return self.rb(a)
        return self.rw(a)

    def put(self, ea, v, byte):
        kind, a = ea
        if byte:
            self.wb(a, v)
        else:
            self.ww(a, v)

    # ---- status
    def set_lae(self, v, byte=False):
        st = self.st & ~(ST_LGT | ST_AGT | ST_EQ | ST_OP)
        if byte:
            v &= 0xFF
            s = v - 256 if v & 0x80 else v
            if bin(v).count('1') & 1:
                st |= ST_OP
        else:
            v &= 0xFFFF
            s = v - 65536 if v & 0x8000 else v
        if v:
            st |= ST_LGT
        if s > 0:
            st |= ST_AGT
        if v == 0:
            st |= ST_EQ
        self.st = st

    def add(self, a, b, byte=False, sub=False):
        mask, sign = (0xFF, 0x80) if byte else (0xFFFF, 0x8000)
        if sub:
            r = (b - a) & mask
            carry = b >= a
            ov = ((b ^ a) & (b ^ r) & sign) != 0
        else:
            r = (a + b) & mask
            carry = (a + b) > mask
            ov = (~(a ^ b) & (a ^ r) & sign) != 0
        self.set_lae(r, byte)
        self.st &= ~(ST_C | ST_OV)
        if carry:
            self.st |= ST_C
        if ov:
            self.st |= ST_OV
        return r

    def compare(self, s, d, byte=False):
        mask, sign = (0xFF, 0x80) if byte else (0xFFFF, 0x8000)
        s &= mask
        d &= mask
        ss = s - (mask + 1) if s & sign else s
        sd = d - (mask + 1) if d & sign else d
        st = self.st & ~(ST_LGT | ST_AGT | ST_EQ | ST_OP)
        if s > d:
            st |= ST_LGT
        if ss > sd:
            st |= ST_AGT
        if s == d:
            st |= ST_EQ
        if byte and bin(s).count('1') & 1:
            st |= ST_OP
        self.st = st

    # ---- execution
    def step(self):
        op = self.fetch()
        self.icount += 1
        self.execute(op)

    def execute(self, op):
        if op >= 0x4000:
            self.format1(op)
        elif op >= 0x2000:
            self.format3(op)
        elif op >= 0x1000:
            self.jump(op)
        elif op >= 0x0800:
            self.shift(op)
        elif op >= 0x0400:
            self.single(op)
        elif op >= 0x0200:
            self.immediate(op)
        else:
            raise RuntimeError('illegal opcode %04X at %04X' % (op, self.pc - 2))

    def format1(self, op):
        code = op >> 12
        byte = code & 1
        td, d, ts, s = (op >> 10) & 3, (op >> 6) & 15, (op >> 4) & 3, op & 15
        src = self.ea(ts, s, byte)
        sv = self.get(src, byte)
        dst = self.ea(td, d, byte)
        kind = code >> 1
        if kind == 2:  # SZC / SZCB
            r = self.get(dst, byte) & ~sv
            self.set_lae(r, byte); self.put(dst, r, byte)
        elif kind == 3:  # S / SB
            r = self.add(sv, self.get(dst, byte), byte, sub=True); self.put(dst, r, byte)
        elif kind == 4:  # C / CB
            self.compare(sv, self.get(dst, byte), byte)
        elif kind == 5:  # A / AB
            r = self.add(sv, self.get(dst, byte), byte); self.put(dst, r, byte)
        elif kind == 6:  # MOV / MOVB
            self.set_lae(sv, byte); self.put(dst, sv, byte)
        elif kind == 7:  # SOC / SOCB
            r = self.get(dst, byte) | sv
            self.set_lae(r, byte); self.put(dst, r, byte)

    def format3(self, op):
        code = (op >> 10) & 7
        d, ts, s = (op >> 6) & 15, (op >> 4) & 3, op & 15
        if code in (4, 5):  # LDCR / STCR
            n = d or 16
            byte = n <= 8
            src = self.ea(ts, s, byte)
            base = (self.reg(12) >> 1) & 0xFFF
            if code == 4:
                v = self.get(src, byte)
                if byte:
                    v >>= 0
                for i in range(n):
                    self.cru[base + i] = (v >> i) & 1
                if base == 0 and n >= 15 and v & 1:   # TMS9901 timer load
                    self.t_load, self.t_start = (v >> 1) & 0x3FFF, self.icount
                self.set_lae(v, byte)
            else:
                v = 0
                for i in range(n):
                    v |= self.cru_in(base + i) << i
                self.put(src, v, byte)
                self.set_lae(v, byte)
            return
        src = self.ea(ts, s, False)
        sv = self.get(src, False)
        if code == 0:  # COC
            dv = self.reg(d)
            self.st = (self.st | ST_EQ) if (sv & dv) == sv else (self.st & ~ST_EQ)
        elif code == 1:  # CZC
            dv = self.reg(d)
            self.st = (self.st | ST_EQ) if (sv & dv) == 0 else (self.st & ~ST_EQ)
        elif code == 2:  # XOR
            r = self.reg(d) ^ sv
            self.set_lae(r); self.setreg(d, r)
        elif code == 3:
            raise RuntimeError('XOP not supported')
        elif code == 6:  # MPY
            p = self.reg(d) * sv
            self.setreg(d, p >> 16); self.setreg(d + 1, p & 0xFFFF)
        elif code == 7:  # DIV
            hi = self.reg(d)
            if sv <= hi:
                self.st |= ST_OV
            else:
                self.st &= ~ST_OV
                n = (hi << 16) | self.reg(d + 1)
                self.setreg(d, n // sv); self.setreg(d + 1, n % sv)

    # keyboard: columns selected by CRU bits 18-20, rows read at CRU bits 3-10
    KEYMAP = {'=': (0, 0), ' ': (0, 1), 'ENTER': (0, 2), 'FCTN': (0, 4), 'SHIFT': (0, 5), 'CTRL': (0, 6),
              '.': (1, 0), 'L': (1, 1), 'O': (1, 2), '9': (1, 3), '2': (1, 4), 'S': (1, 5), 'W': (1, 6), 'X': (1, 7),
              ',': (2, 0), 'K': (2, 1), 'I': (2, 2), '8': (2, 3), '3': (2, 4), 'D': (2, 5), 'E': (2, 6), 'C': (2, 7),
              'M': (3, 0), 'J': (3, 1), 'U': (3, 2), '7': (3, 3), '4': (3, 4), 'F': (3, 5), 'R': (3, 6), 'V': (3, 7),
              'N': (4, 0), 'H': (4, 1), 'Y': (4, 2), '6': (4, 3), '5': (4, 4), 'G': (4, 5), 'T': (4, 6), 'B': (4, 7),
              '/': (5, 0), ';': (5, 1), 'P': (5, 2), '0': (5, 3), '1': (5, 4), 'A': (5, 5), 'Q': (5, 6), 'Z': (5, 7),
              'J1FIRE': (6, 0), 'J1LEFT': (6, 1), 'J1RIGHT': (6, 2), 'J1DOWN': (6, 3), 'J1UP': (6, 4)}

    def timer(self):
        """The TMS9901 timer: 46875 counts a second, counting down from the
        load value; the harness runs 300000 instructions a second."""
        if not self.t_load:
            return 0
        return self.t_load - ((self.icount - self.t_start) * 5 // 32) % self.t_load

    def cru_in(self, bit):
        if self.cru.get(0, 0) and 1 <= bit <= 14:      # clock mode: the timer
            return (self.timer() >> (bit - 1)) & 1
        if 3 <= bit <= 10:
            col = self.cru.get(18, 0) | (self.cru.get(19, 0) << 1) | (self.cru.get(20, 0) << 2)
            for k in self.keys:
                if self.KEYMAP[k] == (col, bit - 3):
                    return 0
        return 1

    def jump(self, op):
        code = (op >> 8) & 15
        disp = op & 0xFF
        if disp & 0x80:
            disp -= 256
        st = self.st
        L, A, E, C, O, P = (st & ST_LGT, st & ST_AGT, st & ST_EQ, st & ST_C, st & ST_OV, st & ST_OP)
        if code >= 13:  # SBO / SBZ / TB
            bit = ((self.reg(12) >> 1) + disp) & 0xFFF
            if code == 13:
                self.cru[bit] = 1
            elif code == 14:
                self.cru[bit] = 0
            else:
                self.st = (self.st | ST_EQ) if self.cru_in(bit) else (self.st & ~ST_EQ)
            return
        take = [True, not A and not E, not L or E, E, L or E, A, not E, not C, C,
                not O, not L and not E, L and not E, P][code]
        if take:
            self.pc = (self.pc + 2 * disp) & 0xFFFF

    def shift(self, op):
        code = (op >> 8) & 3
        n = (op >> 4) & 15
        r = op & 15
        if n == 0:
            n = self.reg(0) & 15 or 16
        v = self.reg(r)
        carry = 0
        ov = False
        for _ in range(n):
            if code == 0:  # SRA
                carry = v & 1
                v = (v >> 1) | (v & 0x8000)
            elif code == 1:  # SRL
                carry = v & 1
                v >>= 1
            elif code == 2:  # SLA
                carry = (v >> 15) & 1
                nv = (v << 1) & 0xFFFF
                if (nv ^ v) & 0x8000:
                    ov = True
                v = nv
            else:  # SRC
                carry = v & 1
                v = (v >> 1) | (carry << 15)
        self.setreg(r, v)
        self.set_lae(v)
        self.st &= ~(ST_C | ST_OV)
        if carry:
            self.st |= ST_C
        if ov:
            self.st |= ST_OV

    def single(self, op):
        code = (op >> 6) & 15
        ts, s = (op >> 4) & 3, op & 15
        ea = self.ea(ts, s, False)
        if code == 0:  # BLWP
            a = ea[1] if ea[0] == 'm' else ea[1]
            nwp, npc = self.rw(a), self.rw(a + 2)
            owp, opc, ost = self.wp, self.pc, self.st
            self.wp = nwp
            self.setreg(13, owp); self.setreg(14, opc); self.setreg(15, ost)
            self.pc = npc
        elif code == 1:  # B
            self.pc = ea[1]
        elif code == 2:  # X
            self.execute(self.get(ea, False))
        elif code == 3:  # CLR
            self.put(ea, 0, False)
        elif code == 4:  # NEG
            v = self.get(ea, False)
            r = self.add(v, 0, sub=True); self.put(ea, r, False)
        elif code == 5:  # INV
            r = ~self.get(ea, False) & 0xFFFF
            self.set_lae(r); self.put(ea, r, False)
        elif code in (6, 7, 8, 9):  # INC INCT DEC DECT
            v = self.get(ea, False)
            k = (1, 2, 1, 2)[code - 6]
            r = self.add(k, v, sub=code >= 8)
            self.put(ea, r, False)
        elif code == 10:  # BL
            self.setreg(11, self.pc)
            self.pc = ea[1]
        elif code == 11:  # SWPB
            v = self.get(ea, False)
            self.put(ea, ((v << 8) | (v >> 8)) & 0xFFFF, False)
        elif code == 12:  # SETO
            self.put(ea, 0xFFFF, False)
        elif code == 13:  # ABS
            v = self.get(ea, False)
            self.set_lae(v)
            if v & 0x8000:
                self.put(ea, (-v) & 0xFFFF, False)
        else:
            raise RuntimeError('illegal opcode %04X' % op)

    def immediate(self, op):
        code = (op >> 5) & 31
        r = op & 15
        if code == 16:  # LI
            v = self.fetch(); self.setreg(r, v); self.set_lae(v)
        elif code == 17:  # AI
            v = self.fetch(); self.setreg(r, self.add(v, self.reg(r)))
        elif code == 18:  # ANDI
            v = self.reg(r) & self.fetch(); self.setreg(r, v); self.set_lae(v)
        elif code == 19:  # ORI
            v = self.reg(r) | self.fetch(); self.setreg(r, v); self.set_lae(v)
        elif code == 20:  # CI
            self.compare(self.reg(r), self.fetch())
        elif code == 21:  # STWP
            self.setreg(r, self.wp)
        elif code == 22:  # STST
            self.setreg(r, self.st)
        elif code == 23:  # LWPI
            self.wp = self.fetch()
        elif code == 24:  # LIMI
            self.st = (self.st & ~15) | (self.fetch() & 15)
        elif code == 28:  # RTWP
            self.st, self.pc, self.wp = self.reg(15), self.reg(14), self.reg(13)
        elif code in (26, 27, 29, 30, 31):  # IDLE RSET CKON CKOF LREX
            pass
        else:
            raise RuntimeError('illegal opcode %04X' % op)

    # ---- running
    def start(self):
        b0 = self.banks[0]
        assert b0[0] == 0xAA, 'no cartridge header'
        plist = (b0[6] << 8) | b0[7]
        entry = plist - 0x6000
        self.pc = (b0[entry + 2] << 8) | b0[entry + 3]

    def run_until(self, pc, limit=5000000, bank=None):
        """Run until the program counter reaches pc (frame flag set every 5000 instructions);
        with bank, only in that code bank (another bank may have code at the same address)."""
        start = self.icount
        while True:
            for _ in range(5000):
                if self.pc == pc and (bank is None or pc < 0x6000 or pc >= 0x8000
                                      or self.bank % len(self.banks) == bank):
                    return self.icount - start
                self.step()
            self.vdp.frame_end()
            if self.icount - start > limit:
                raise RuntimeError('pc %04X not reached' % pc)

    def run_frame(self, instructions=5000):
        for _ in range(instructions):
            self.step()
        self.vdp.frame_end()


def save_png(img, path, scale=3):
    from PIL import Image
    im = Image.new('RGB', (256, 192))
    px = im.load()
    for y in range(192):
        for x in range(256):
            px[x, y] = PALETTE[img[y][x]]
    im.resize((256 * scale, 192 * scale), Image.NEAREST).save(path)
    return im


def load_banks(path):
    data = open(path, 'rb').read()
    return [data[i:i + 0x2000] for i in range(0, len(data), 0x2000)] or [b'']


def label(listing, name):
    """Address of a label in an xas99 listing."""
    return label_bank(listing, name)[0]


def label_bank(listing, name):
    """Address and code bank of a label in an xas99 listing."""
    import re
    bank = 0
    for line in open(listing):
        b = re.search(r'\s+BANK\s+(\w+)', line)
        if b and not line.lstrip().startswith('*'):
            bank = 0 if b.group(1).upper() == 'ALL' else int(b.group(1))
        m = re.match(r'\s*\d+\s+([0-9A-F]{4})\s+[0-9A-F]{4}\s+\d*\s*%s\s' % re.escape(name), line)
        if m:
            return int(m.group(1), 16), bank
    raise KeyError(name)


def to_png(img):
    from PIL import Image
    im = Image.new('RGB', (256, 192))
    px = im.load()
    for y in range(192):
        for x in range(256):
            px[x, y] = PALETTE[img[y][x]]
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cart')
    ap.add_argument('--frames', type=int, default=30)
    ap.add_argument('--shot', default=None)
    ap.add_argument('--strip', type=int, default=0,
                    help='also save this many following frames side by side')
    a = ap.parse_args()
    ti = TI99(load_banks(a.cart))
    ti.start()
    for _ in range(a.frames):
        ti.run_frame()
    print('instructions: %d, pc=%04X' % (ti.icount, ti.pc))
    if a.shot:
        save_png(ti.vdp.render(), a.shot)
        if a.strip:
            from PIL import Image
            frames = []
            for _ in range(a.strip):
                frames.append(ti.vdp.render())
                ti.run_frame()
            out = Image.new('RGB', (256 * 3 * a.strip + 8 * (a.strip - 1), 192 * 3), (40, 40, 40))
            for i, f in enumerate(frames):
                im = Image.new('RGB', (256, 192))
                px = im.load()
                for y in range(192):
                    for x in range(256):
                        px[x, y] = PALETTE[f[y][x]]
                out.paste(im.resize((768, 576), Image.NEAREST), (i * (768 + 8), 0))
            out.save(a.shot.replace('.png', '_frames.png'))


if __name__ == '__main__':
    main()
