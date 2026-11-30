# Beyond Castle Wolfenstein 2D

A TI-99/4A cartridge port of Beyond Castle Wolfenstein, in TMS9900 assembly.
See `design.md` for the design decisions.

## Build

    ./build.sh

This fetches the xdt99 tools into `~/xdt99` if needed, converts the game
data, assembles `src/main.asm` into the cartridge, runs the build's
checks, and writes screenshots.

Output in `build/`:

- `BCW2DC.bin`: the cartridge image (64 banks of 8 KB, 512 KB,
  non-inverted), used by the tests. The free banks hold a copy of bank 0,
  so the cartridge starts whichever bank the machine powers up in.
- `bunker_rooms.png`: the start-up bunker's 64 rooms as the cartridge
  draws them.
- `bunker_new_rooms.png`: a new bunker built with the A key.
- `milestone2.png`: the start room, 3 frames in a row.

## Title and end pictures

`data/pictures/title.png` and `end.png` (256 x 192) are the PC's pictures,
written by the first build. Edit them in any paint program using the TI's
15 colors; the next `build.sh` uses your files. Within each row of 8
pixels (on the 8-pixel grid) only two colors can show; the build keeps the
two used most there. Delete a file to get the PC's picture back.

## Voices

The build uses the PC version's voices. To use your
own, put them in `data/voices`, one file each (WAV or any format ffmpeg
reads, mono, short); a missing file keeps the PC voice:

| File | Voice |
|---|---|
| `voice0.wav` | a death scream |
| `voice1.wav` | "Stop!" |
| `voice2.wav` | "Heil!" |
| `voice3.wav` | "Come here!" |
| `voice4.wav` | "Your pass!" |
| `voice5.wav` | "Alert!" |
| `voice6.wav` | a second death scream |

`build.sh` turns them into 4-bit samples for the TI sound chip (no Speech
Synthesizer needed). If they play too fast or too slow, change
`VOICE_DELAY` in `tools/convert.py` (higher is slower).

## Emulators

`build.sh` also writes the cartridge for emulators, in its own folders:

- `BCW2D_99er/BCW2D_8.bin` for Classic99 and JS99er. The `8` at the end of
  the name tells Classic99 the banks are non-inverted.
  - Classic99: Cartridge > User > Open, and pick `BCW2D_8.bin`.
  - JS99er (js99er.net): open the file as a cartridge (module).
- `BCW2D_MAME/BCW2D.rpk` for MAME: a zip with `BCW2D_8.bin` and a
  `layout.xml` that names the board type `paged378` (non-inverted, up to
  512 KB). MAME needs the TI-99/4A system ROMs (`ti99_4a`):

      mame ti99_4a -ioport peb -ioport:peb:slot2 32kmem -cart BCW2D_MAME/BCW2D.rpk

  The game needs the 32K memory expansion (`32kmem` in a PEB slot);
  without it the game says so on the screen. With a disk controller and
  a disk image in DSK1 (saving to disk, the test save, a custom bunker),
  and MAME's log written to `error.log` in the current folder:

      mame ti99_4a -ioport peb -ioport:peb:slot2 32kmem -ioport:peb:slot8 tifdc \
          -flop1 BCW2D_99er/BCW_TEST.dsk -cart BCW2D_MAME/BCW2D.rpk -oslog

On the TI title screen, press a key, then pick BCW 2D from the menu.
A test save: `python3 tools/test_save_disk.py` writes `BCW2D_99er/BCW_TEST.dsk`,
a disk image with a saved game: the player in the level-2 room with the
most guards (room 38 in the starting bunker), with the dagger, tool kit,
first aid kit, bomb, all five passes and 10 bullets. Load it into
JS99er's DSK1 before starting the game, then pick D on the menu.

A custom bunker from the BCW Editor: put `optionz.dat` in `data/` before
building (it goes into the cartridge), or run
`python3 tools/optionz_disk.py path/to/optionz.dat` for a disk image
(`BCW2D_99er/BCW_MAP.dsk`, file OPTIONZ) to load into DSK1. Either way the
menu shows E) New game, custom bunker; the disk's copy comes first.

On the menu, H shows the game control keys. With a disk controller, the
game is also saved to DSK1 (BCW2DSAVE) and read back at start-up.
To use joystick 1, push the stick up once: it then moves the player, fire
plus a direction aims the gun, and fire with the stick centered shoots.

## The two builds, emulators and hardware

The project creates two builds of the same game.

- `BCW2D_99er/BCW2D_8.bin`: the raw cartridge image, 512 KB (64 banks of
  8 KB), non-inverted bank switching. The `8` at the end of the name
  stands for the 74LS378 (or 74LS377) bank-switching latch, which has
  only normal (non-inverted) outputs; emulators read it to pick the
  scheme.
  - JS99er: open it as a cartridge (module). Tested.
  - Classic99: Cartridge > User > Open, and pick `BCW2D_8.bin`.
  - FinalGROM 99 (SD card cartridge for a real TI): it runs ROM images of
    up to 1 MB with write-to-ROM bank switching, so this file should run
    on it. Not tested yet.
- `BCW2D_MAME/BCW2D.rpk`: the same `.bin` zipped with a `layout.xml` that
  names the board type `paged378`.
  - MAME: the `paged378` cartridge type has been in MAME since 0.165
    (August 2015), so any MAME from 0.165 on should load it. Tested with
    MAME 0.264.
  - JS99er also reads RPKs of type `paged378`.
  - MAME needs the TI-99/4A system ROMs (`ti99_4a`) and, for the disk
    controller, `ti99_fdc.zip` (`fdc_dsr.u26`, `fdc_dsr.u27`).

### Burning an EPROM

Burn `BCW2D_8.bin` as it is, onto a 512 KB cartridge board with
non-inverted ('378) bank switching, such as the "red" 64K-512K
non-inverted board or the UberGROM (512 KB non-inverted flash). It takes
a 4 Mbit part (27C040 EPROM, or 29F040 flash on boards for it). Nothing
else is needed: the file is the complete 512 KB image, bank 0 first, and
the spare banks hold copies of bank 0, so the game starts whichever bank
the board powers up in. Inverted ('379, "black") boards will not run it.

### What the game needs

- The 32K memory expansion (required). In MAME:
  `-ioport peb -ioport:peb:slot2 32kmem`. Without it the game shows a
  message saying it needs the 32K memory expansion.
- Disk drive 1 (optional, for saving to disk). In MAME:
  `-ioport:peb:slot8 tifdc -flop1 <disk>.dsk`; in JS99er, load a disk
  image into DSK1. With a disk, Esc saves the game to `DSK1.BCW2DSAVE`
  and it is read back at start-up; without one, a save stays in memory
  until the TI is turned off.
- F18A: the game runs on the F18A video card (tested), with smoother
  sprites. It uses the standard TMS9918A graphics modes, so no special
  build is needed.

### MAME command line for testing

From the `BCW2D_MAME` folder, with the disk controller, a disk in DSK1,
MAME's debugger script (sounds and voices logged to `error.log`, memory
dumps every couple of seconds) and the console output kept in
`mame_console.log` (fish shell):

    cd ~/Documents/Code_Projects/BeyondCastleWolfenstein-2D/BCW2D_MAME; and mame ti99_4a -rompath ~/Documents/Code_Projects/mame_roms -ioport peb -ioport:peb:slot2 32kmem -ioport:peb:slot8 tifdc -flop1 <disk>.dsk -cart BCW2D.rpk -window -debug -debugscript bcw_debug.dbg -log -oslog 2>&1 | tee mame_console.log

## Folders

- `src/main.asm`: the cartridge program; `src/rooms.asm`: moving between
  cells and rooms.
- `src/gen/`: data written by `tools/convert.py` (do not edit).
- `tools/convert.py`: converts the game data.
- `tools/ti99harness.py`: headless TI-99/4A for tests and screenshots.
- `data/`: `optiona.dat` and `optionc.dat` from the original DOS release.
- `test/`: checks run by `build.sh`.

## License

PolyForm Noncommercial License 1.0.0: see `LICENSE`. You may use, copy,
change, and share this software for any noncommercial purpose. Selling it,
or cartridges or other copies of it, is not allowed without the author's
permission.

Required Notice: Copyright (c) 2026 Priglmeier
