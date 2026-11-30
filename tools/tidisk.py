"""TI disk images (V9T9 sector dumps, 360 sectors: 90 KB single-sided)
with INTERNAL FIXED 128 files, as the game reads and writes them
(src/disk.asm): read the files of an image, write an image."""


def write_image(files, label='BCW2D'):
    """files: {name: [128-byte records]} -> the image's bytes."""
    sec = [bytearray(256) for _ in range(360)]
    vib = sec[0]
    vib[0:10] = label.ljust(10)[:10].encode()
    vib[10:12] = (360).to_bytes(2, 'big')
    vib[12] = 9
    vib[13:16] = b'DSK'
    vib[16] = 0x20
    vib[17], vib[18], vib[19] = 40, 1, 1
    used = {0, 1}
    names = sorted(files)
    assert len(names) <= 32
    nxt = 34                                    # where the TI controller puts data
    fdrs = []
    for i, name in enumerate(names):
        recs = files[name]
        data = [b''.join(recs[j:j + 2]).ljust(256, b'\0') for j in range(0, len(recs), 2)]
        fsec = 2 + i
        used.add(fsec)
        fdrs.append(fsec)
        fdr = sec[fsec]
        fdr[0:10] = name.ljust(10).encode()
        fdr[12] = 0x02                          # INTERNAL, FIXED
        fdr[13] = 2                             # records per sector
        fdr[14:16] = len(data).to_bytes(2, 'big')
        fdr[17] = 128
        fdr[18:20] = len(recs).to_bytes(2, 'little')
        n = len(data) - 1                       # one cluster: start, last offset
        fdr[28] = nxt & 0xFF
        fdr[29] = ((nxt >> 8) & 0x0F) | ((n & 0x0F) << 4)
        fdr[30] = (n >> 4) & 0xFF
        for j, d in enumerate(data):
            assert nxt + j < 360, 'the disk is full'
            sec[nxt + j][:] = d
            used.add(nxt + j)
        nxt += len(data)
    for k, f in enumerate(fdrs):
        sec[1][2 * k:2 * k + 2] = f.to_bytes(2, 'big')
    for s in list(used) + list(range(360, 1600)):
        if 56 + s // 8 < 256:
            vib[56 + s // 8] |= 1 << (s % 8)
    return b''.join(bytes(s) for s in sec)


def read_image(img):
    """{name: [128-byte records]} of the INTERNAL/DISPLAY FIXED 128 files."""
    sec = lambda n: img[n * 256:(n + 1) * 256]
    out = {}
    idx = sec(1)
    for k in range(0, 256, 2):
        f = int.from_bytes(idx[k:k + 2], 'big')
        if not f:
            break
        fdr = sec(f)
        name = fdr[0:10].decode('latin-1').rstrip()
        if fdr[17] != 128 or fdr[12] & 0x81:
            continue                            # not FIXED 128
        nrec = int.from_bytes(fdr[18:20], 'little')
        data = b''
        p = 28
        while p < 256 and len(data) < nrec * 128:
            a, b, c = fdr[p], fdr[p + 1], fdr[p + 2]
            start = a | ((b & 0x0F) << 8)
            last = (b >> 4) | (c << 4)
            if start == 0 and last == 0 and p > 28:
                break
            done = len(data) // 256
            for s in range(start, start + last + 1 - done):
                data += sec(s)
            p += 3
        out[name] = [data[i * 128:(i + 1) * 128] for i in range(nrec)]
    return out
