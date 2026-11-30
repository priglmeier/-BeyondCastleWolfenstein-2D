#!/bin/sh
# Build Beyond Castle Wolfenstein 2D, run the checks, and take test screenshots.
# xdt99 (https://github.com/endlos99/xdt99) is fetched into ~/xdt99 if missing.
set -e
cd "$(dirname "$0")"
XDT=${XDT99:-$HOME/xdt99}
[ -f "$XDT/xas99.py" ] || git clone --depth 1 https://github.com/endlos99/xdt99 "$XDT"
python3 tools/convert.py
rm -f build/bcw2d_b*.bin
(cd src && python3 "$XDT/xas99.py" -R -b -o ../build/bcw2d.bin -L ../build/bcw2d.lst main.asm)
# cartridge image: code banks 0-5 and data banks 6-63, 8 KB each,
# non-inverted (banks in file order). The free banks get a copy of bank 0
# (header and start-up), because an emulator or a cartridge board may
# start in any bank (Classic99 starts in the last one).
python3 - <<'PY'
import os, zipfile
code, used = b'', []
for n in range(6):
    c = open('build/bcw2d_b%d.bin' % n, 'rb').read()
    assert len(c) <= 8192, 'code bank %d is full: %d bytes' % (n, len(c))
    used.append(len(c))
    code += c.ljust(8192, b'\0')
out = bytearray(code + open('build/databanks.bin', 'rb').read())
free = [n for n in range(len(out) // 8192) if not any(out[n * 8192:(n + 1) * 8192])]
for n in free:
    out[n * 8192:(n + 1) * 8192] = out[:8192]
out = bytes(out)
open('build/BCW2DC.bin', 'wb').write(out)
print('BCW2DC.bin: code banks use %s bytes, %d banks, %d KB (%s %s a copy of bank 0)'
      % (' + '.join(map(str, used)), len(out) // 8192, len(out) // 1024,
         ('banks ' if len(free) > 1 else 'bank ') + (', '.join(map(str, free)) if len(free) < 4
             or free != list(range(free[0], free[-1] + 1)) else '%d-%d' % (free[0], free[-1])),
         'hold' if len(free) > 1 else 'holds'))
# Classic99 and JS99er: one .bin, the name ends in 8 (non-inverted banks)
os.makedirs('BCW2D_99er', exist_ok=True)
open('BCW2D_99er/BCW2D_8.bin', 'wb').write(out)
# MAME: an .rpk (a zip with the ROM and layout.xml, board type paged378)
os.makedirs('BCW2D_MAME', exist_ok=True)
layout = """<?xml version="1.0" encoding="utf-8"?>
<romset version="1.0">
   <resources>
      <rom id="romimage" file="BCW2D_8.bin"/>
   </resources>
   <configuration>
      <pcb type="paged378">
         <socket id="rom_socket" uses="romimage"/>
      </pcb>
   </configuration>
</romset>
"""
with zipfile.ZipFile('BCW2D_MAME/BCW2D.rpk', 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('layout.xml', layout)
    z.writestr('BCW2D_8.bin', out)
print('emulator files: BCW2D_99er/BCW2D_8.bin (Classic99, JS99er), BCW2D_MAME/BCW2D.rpk (MAME)')
# MAME's debugger script (mame ... -debug -debugscript bcw_debug.dbg):
# - about every 2 seconds of play (36 TTICK calls, TTICK is in every
#   bank) the scratchpad and the 32K are saved to files in BCW2D_MAME,
#   so after a freeze or a crash the last ones show the game just
#   before it
# - every sound the game starts goes to error.log (one line each: what,
#   its registers, the caller, the code bank, the room, the CPU cycle)
import re
labels = {}
bank = None
for line in open('build/bcw2d.lst'):
    m = re.match(r'\s*[0-9A-F]+\s+BANK\s+(ALL|\d+)', line)
    if m:
        bank = None if m.group(1) == 'ALL' else int(m.group(1))
        continue
    m = re.match(r'\s*\d+\s+([0-9A-F]{4})\s+[0-9A-F]{4}\s+\d*\s*([A-Z0-9_]+)\s', line)
    if m and m.group(2) not in labels:
        labels[m.group(2)] = (m.group(1), bank)
def bp(name, cond, text, args):
    a, bk = labels[name]
    if bk is not None:
        cond = '(%s)&&(w@a20a==%x)' % (cond, 0x6000 + 2 * bk)
    return ('bpset %s,%s,{logerror "%-6s %s bk=%%04X rm=%%d r11=%%04X s=%%04X %%04X t=%%d\\n",'
            '%s%sw@a20a,w@a200,r11,w@r10,w@(r10+2),totalcycles;g}\n'
            % (a, cond, name, text, args, ',' if args else ''))
dbg = ('bpset %s,(temp0=temp0+1)%%24==0,{save bcw_scratch.bin,8300,100;'
       'save bcw_ram_low.bin,2000,2000;save bcw_ram_high.bin,a000,6000;g}\n'
       % labels['TTICK'][0])
dbg += bp('SNDNOI', '1', 'ctl=%04X frames=%d sgq=%04X', 'r13,r14,w@b410')
dbg += bp('SNDTON', '1', 'per=%04X frames=%d sgq=%04X', 'r13,r14,w@b410')
dbg += bp('SNDOFF', '1', '', '')
dbg += bp('VOICE', '1', 'voice=%d', 'r13')
for n in ('GUNSND', 'SPKSHT', 'DOSPK', 'SPKNOI', 'SCRGRB'):
    dbg += bp(n, '1', 'sgq=%04X', 'w@b410')
open('BCW2D_MAME/bcw_debug.dbg', 'w').write(dbg + 'g\n')
PY
python3 test/test_rooms.py
python3 test/test_builder.py
python3 test/test_save.py
python3 test/test_notsaved.py
python3 test/test_joystick.py
python3 test/test_ctrlkeys.py
python3 test/test_disk.py
python3 test/test_wallbump.py
python3 test/test_bomb.py
python3 test/test_no32k.py
