"""The saved-game packer (the same format as PACK / UNPACK in src/save.asm).

Tokens: T < 80h: T+1 literal bytes follow.
        T >= 80h: a match of ((T >> 4) & 7) + 3 bytes (3-10) at offset
        ((T & 0Fh) << 8 | next byte) bytes back (1-4095).
Matches are found with a 256-entry table indexed by a hash of 3 bytes.

Before packing, each room's unused bytes 51h-7Fh (rooms 1-63; room 0
holds the variables) are left out: 16 KB becomes 13423 bytes (SQZ in
src/mainloop.asm; Dec 2026, to fit the save in less memory). Unpacking
puts them back as zeros (UNSQ)."""

PKLEN = 256 + 63 * (0x51 + 0x80)        # 13423


def squeeze(b):
    out = bytearray(b[:256])
    for r in range(1, 64):
        out += b[r * 256:r * 256 + 0x51] + b[r * 256 + 0x80:r * 256 + 0x100]
    return bytes(out)


def expand(c):
    out = bytearray(c[:256])
    for r in range(1, 64):
        p = 256 + (r - 1) * (0x51 + 0x80)
        out += c[p:p + 0x51] + bytes(0x2F) + c[p + 0x51:p + 0x51 + 0x80]
    return bytes(out)

def hash3(a, b, c):
    return ((a << 2) ^ (b << 1) ^ c ^ (a >> 6)) & 0xFF

def pack(src):
    return pack_raw(squeeze(src) if len(src) == 0x4000 else src)


def pack_raw(src):
    H = [0xFFFF] * 256
    out = bytearray()
    i, lit, lits = 0, 0, 0
    n = len(src)
    def flush():
        nonlocal lit
        if lit:
            out.append(lit - 1)
            out.extend(src[lits:lits + lit])
            lit = 0
    while i < n:
        if i + 2 < n:
            h = hash3(src[i], src[i + 1], src[i + 2])
            c = H[h]
            H[h] = i
            if c != 0xFFFF and i - c <= 4095 and src[c:c + 3] == src[i:i + 3]:
                m = 3
                while m < 10 and i + m < n and src[c + m] == src[i + m]:
                    m += 1
                flush()
                off = i - c
                out.append(0x80 | ((m - 3) << 4) | (off >> 8))
                out.append(off & 0xFF)
                i += m
                continue
        if lit == 0:
            lits = i
        lit += 1
        i += 1
        if lit == 128:
            flush()
    flush()
    return bytes(out)

def unpack(data, n=0x4000):
    if n >= 0x4000:
        return expand(unpack_raw(data, PKLEN))
    return unpack_raw(data, n)


def unpack_raw(data, n):
    out = bytearray()
    p = 0
    while len(out) < n:
        t = data[p]; p += 1
        if t < 0x80:
            out.extend(data[p:p + t + 1]); p += t + 1
        else:
            m = ((t >> 4) & 7) + 3
            off = ((t & 0x0F) << 8) | data[p]; p += 1
            for _ in range(m):
                out.append(out[-off])
    return bytes(out)

if __name__ == '__main__':
    import glob, os
    for f in sorted(glob.glob(os.path.expanduser('~/bcw-oracle/traces/state_*_4000.bin'))):
        s = open(f, 'rb').read()[0x5B08 + 0x3000:0x5B08 + 0x7000]
        p = pack(s)
        assert unpack(p) == expand(squeeze(s))   # (bytes >51->7F: never used, zeros)
        print(os.path.basename(f), len(p))
