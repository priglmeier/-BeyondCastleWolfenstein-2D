# Beyond Castle Wolfenstein 2D

A TI-99/4A cartridge port of Beyond Castle Wolfenstein, in TMS9900 assembly.
See `design.md` for the design decisions and `translation.md` for which
routines are translated and checked.

## Build

    ./build.sh

This fetches the xdt99 tools into `~/xdt99` if needed, converts the game
data from the Rust port, assembles `src/main.asm` into a 32-bank cartridge,
steps through all 64 rooms checking each against the Python reference,
compares new bunkers with the Rust port, saves and resumes a game
(`test/test_save.py`), checks the "Not saved" path (`test/test_notsaved.py`) and joystick 1
(`test/test_joystick.py`), the CTRL and FCTN keys (`test/test_ctrlkeys.py`),
saving to disk with a pretend disk controller (`test/test_disk.py`), the
room drawn again after the wall flash (`test/test_wallbump.py`), the placed
bomb staying put (`test/test_bomb.py`), and
writes screenshots.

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

The build uses the PC version's voices from the Rust port. To use your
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

## Checking translated routines against the Rust port

    python3 test/record_traces.py                 # everything
    python3 test/record_traces.py demo direct     # some scenarios

Scenarios: `demo`, `walk_1985`, `walk_42`, `walk_1941`, `direct`, `toolkeys` (the tool kit and keys, only when named) (also as two halves, `direct_rec` then `direct_test`, when one command may run only a few minutes). Each takes
10 to 20 seconds. This needs a Rust compiler. Without root, Ubuntu's packages can be unpacked
into `~/rust`:

    mkdir -p ~/rustdeb && cd ~/rustdeb
    apt-get download rustc cargo libstd-rust-1.75 libstd-rust-dev libssh2-1
    for d in *.deb; do dpkg -x $d ~/rust; done
    export LD_LIBRARY_PATH=~/rust/usr/lib/x86_64-linux-gnu:~/rust/usr/lib

The Rust port is copied and built in `~/bcw-oracle`; it is never changed.

## QA: the whole game against the Rust port

    python3 tools/qa.py 1 2                          # random walks
    python3 tools/qa.py --polls 3960 --keys test/qa/wrong_pass.keys
    python3 tools/qa.py --polls 3990 --keys test/qa/bribe.keys
    python3 tools/qa.py --polls 3990 --passes 18 --keys test/qa/right_pass.keys

The same keys are played on the headless TI and in the Rust port, and the
whole game state (the variables and the bunker) is compared at every
keyboard read. In `build/qa/`: `NAME_lock.txt` (agree, or the first read
where they differ and the variables that differ), `NAME_events.log` (room,
level, cell, passes, the pass shown, marks, bullets, aid kits, bombs,
health, gun, alarm, a guard waiting for a pass, the status text, the room's
objects). A run is about 30 keyboard reads a second; one command may run
only a few minutes, so keep `--polls` near 4000. `--passes` plays the TI
alone (no comparison). `QA_ROWS=1` also logs the four status rows.

`--perf` also estimates the TI's CPU time per video frame (the
listing's cycle counts plus wait states; slower): the busy cycles between
frames (50,000 is one frame), the frames missed (and those while a voice
plays, which the CPU plays itself), where the longest waits were, and the
game's own counters (`MISSED`, `LATE`).

The end of the game (the guard rooms before room 60, the bomb by the
bulletproof door, the walk out, the win), for bunkers C, A and E (E reads
`build/qa/OPTIONZ.DAT`, a bunker from the BCW Editor):

    python3 test/test_endgame.py C A E --perf          # about an hour each
    python3 test/test_endgame.py C --guards-only --perf --polls 4000
    python3 test/test_win.py C A E                     # the win at each skill level

`test_endgame.py` saves a game near room 60 and resumes it on both
machines; a driver plays the TI (passes shown, "Come here !" answered)
and its keys are played again in the Rust port. Its comparison leaves out
the two sound bytes the TI's silent guard steps do not set (more than 2
guards in a room). The TI's Heil pacing in room 60 (at least 3 s apart)
makes the two differ from the first Heil there on. `test_win.py` marks
the bomb as set in room 60 in a new game and walks out of room 1 and
back: the blast, the end picture, the telegram, the next skill level,
the new game, the menu and menu C (screens in `build/qa/win_*.png`).

Also in `test/qa/`: `desk_officer.keys` (shoot the officer at his desk
in room 2 from below, then search from beside the desk).

    python3 test/test_sprites.py 31 --polls 2600     # the sprite check
    python3 test/test_sprites.py --keys test/qa/desk_officer.keys --polls 700
    python3 test/test_sprites.py --crowd --polls 120 --keys test/qa/idle.keys

`test/test_sprites.py` checks every sprite update: every character
sprite in the list once, at its cell, in its own patterns, the patterns
in video memory the picture's, each character shown whole within a few
frames on crowded lines, and nothing below the room.

During a QA run the TI waits like the PC (QAMODE, `>B0FE`), so the game
reads the keyboard as often as the PC; in play a waiting step goes as soon
as a key is pressed.

## Folders

- `src/main.asm`: the cartridge program; `src/rooms.asm`: moving between
  cells and rooms.
- `src/gen/`: data written by `tools/convert.py` (do not edit).
- `tools/convert.py`: data conversion from the Rust port.
- `tools/ti99harness.py`: headless TI-99/4A for tests and screenshots.
- `data/`: `optiona.dat` and `optionc.dat` from the original DOS release.
- `test/`: checks run by `build.sh`, and `test/record_traces.py`.
- `tools/oracle.py`: records routine calls in a private copy of the Rust
  port.

## License

PolyForm Noncommercial License 1.0.0: see `LICENSE`. You may use, copy,
change, and share this software for any noncommercial purpose. Selling it,
or cartridges or other copies of it, is not allowed without the author's
permission.

Required Notice: Copyright (c) 2026 Priglmeier
