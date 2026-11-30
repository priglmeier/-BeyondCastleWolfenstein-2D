#!/usr/bin/env python3
"""Put a custom bunker (optionz.dat from the BCW Editor, 16384 bytes) on
a JS99er disk image as DSK1.OPTIONZ (INTERNAL FIXED 128, 128 records),
which menu E plays (src/disk.asm ZLOAD). An existing image keeps its
other files (a saved game, BCW2DSAVE); OPTIONZ is replaced.

usage: tools/optionz_disk.py OPTIONZ.DAT [DISK.dsk]
  (default disk: BCW2D_99er/BCW_MAP.dsk)"""
import os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import tidisk


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'BCW2D_99er', 'BCW_MAP.dsk')
    data = open(src, 'rb').read()
    if len(data) != 0x4000:
        sys.exit('%s: %d bytes; a bunker is 16384 bytes' % (src, len(data)))
    files = tidisk.read_image(open(out, 'rb').read()) if os.path.exists(out) else {}
    files['OPTIONZ'] = [data[i:i + 128] for i in range(0, 0x4000, 128)]
    open(out, 'wb').write(tidisk.write_image(files))
    print('%s: %s' % (out, ', '.join('%s (%d records)' % (n, len(r)) for n, r in sorted(files.items()))))


if __name__ == '__main__':
    main()
