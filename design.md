# Beyond Castle Wolfenstein 2D: design

A port of Beyond Castle Wolfenstein to the TI-99/4A, written in TMS9900
assembly. The game logic follows the Rust port (a copy in `ref/bcw-rust`: its source, assets, Linux program and Cargo files, which the build and the QA tools read; Nov 2026),
which follows the public-domain 8086 source (`BCW.ASM`). The 8086 source is
the reference for exact behavior.

## Target machine

- TI-99/4A console with the 32 KB Memory Expansion.
- TI Speech Synthesizer.
- The game is a bank-switched cartridge of 64 banks of 8 KB (512 KB,
  MAME's paged378; 256 KB until the pictures came in, Nov 2026).
  Writing to `>6000 + 2n` selects bank `n`. Banks 0 and 1 hold the program
  (more code banks are added as the game grows); the other banks hold
  data only.
- Every code bank starts with the same shared segment: the cartridge
  header, the start stub, `FARCAL` (calls into another code bank), and the
  read-only tables. `FARCAL` keeps the current code bank in `CURBNK`, so
  calls can nest; the data bank routines return to that bank too.
- The cartridge menu name is `BCW 2D`.

## Screen

- Graphics II mode (bitmap mode used as tiles): 256x192 pixels, 32x24 tiles.
  Each tile row of 8 pixels has its own 2 colors.
- VDP memory map:

  | Table               | Address | Size  |
  |---------------------|---------|-------|
  | Patterns (3 thirds) | `>0000` | 6 KB  |
  | Name table          | `>1800` | 768 B |
  | Sprite attributes A | `>1B00` | 128 B |
  | Sprite attributes B | `>1B80` | 128 B |
  | Colors (shared)     | `>2000` | 2 KB  |
  | Sprite patterns     | `>3800` | 2 KB  |

- Each third has its own pattern table (VDP register 4 = `>03`), all
  three holding the same patterns; the color table is shared (register
  3 = `>9F`, one 2 KB table at `>2000`, so `>2800`-`>37D7` stays free for
  the save). The real TMS9918A, in bitmap mode with fewer than three
  pattern tables, shows sprites 8-31 that are in the top third again in
  the thirds below (Greg's TI and testers, Dec 2026; JS99er emulates it,
  MAME and the F18A do not, `tools/ti99harness.py` does). So every
  pattern write also goes to `>0800` and `>1000`: `PAT3A` (redraw.asm,
  bank 3) copies the whole first third after `TILESU` and after the
  colored text (`TXLIST`, `WINTEL`), and `P3W` copies each new stamp
  pattern (stamps.asm).

## Room layout (Option B)

- A room is 8 cell columns by 9 cell rows. Each cell is 32 pixels wide and
  16 pixels tall, as in the original.
- Room cells start at screen x 0 and y 8. The room fills the full
  256-pixel width.
- Vertical walls are 4 pixels thick and straddle the tile edge at x = 32k
  (2 pixels on each side). The outer walls show 2 pixels.
- Horizontal walls keep the original 3-line brick pattern on the top tile
  row of each cell boundary.
- Wall tiles are built from 4 tile-column types times wall flags
  (64 patterns). The game builds the name table from the room's 72 cell
  flag bytes:
  - `1`: wall on the left, `2`: wall on the right,
  - `4`: wall on the top, `8`: wall on the bottom,
  - `10h`: the cell with the room's exit door.
- Objects that do not move are drawn into the tiles, as the PC draws
  them: closets (open or shut), the alarm box (glyph 7Eh, 7Fh while it
  rings, blank every other pass, so it blinks), bodies, desks with their
  officers (the PC's desk pictures, the officer part of them, by v59b),
  the placed bomb, and the exit door with its bars. Each is placed
  where the PC draws it (closet, alarm box and door at the top of the
  cell, bodies and desks 8 pixels lower, desks 8 pixels further left,
  the bomb 24 lower; alarm box and bomb 16 pixels right where the PC
  moves them), which is 4 pixels off the TI's tile grid.
- They are stamps (`src/stamps.asm`, bank 2; the pictures are made by
  `tools/convert.py` into bank 31): each tile under one shows a pattern
  of its own (patterns 160-231), the old pattern plus the stamp's
  pixels; rows with stamp pixels take the stamp's color (the color with
  the most pixels in that row), so a few wall pixels beside a closet
  show in cyan (Greg's choice: exact spot, no flicker).
- Shared tiles (Nov 2026): tiles that look alike share one pattern.
  `convert.py` numbers each different stamp tile (its pixels and
  colors); a pattern's key is that number and the name under it
  (`STKEY`), and a count says how many tiles show it (`STSPR`). The long
  desk with seven officers in room 3Ch takes 16 patterns instead of 56,
  so room 3Ch (desk, two closets, the bulletproof door, the bomb) fits;
  before, 72 records ran out and the second closet and a placed bomb
  were cut off or missing. The names under the stamps are kept in video
  memory at the name address + `>400` (`>1C00`-`>1EFF`, free). The
  counts, keys and the boxes below are in `HASHT`+64 (the packer's,
  free while playing; a save that does not fit draws the room again).
- `STUPD` takes off and puts on again only the stamps that change, and
  any stamp whose box (the tiles it may cover, from each stamp's header:
  least and most column and row) meets a changing one's, so the rest of
  the room does not blink. The changing stamps go on first, each tile
  over the old one in place (a tile whose name is a stamp pattern not
  written in this pass is stamped over the name under the stamps;
  `STMRKS`, a bit per name, marks the tiles written), then the old
  stamps come off only where no new tile came: the generals' salute
  changes the desk with no blink (Nov 2026). Every 4th tile it serves a
  due video frame (`FRMCHK`). A tile's pixels are read from the stamps'
  bank only when a new pattern needs them, and the pattern last made for
  each stamp tile picture is kept in video memory (`STCACH`, >1F00) so
  most tiles find their shared pattern without the search. A cleared or newly drawn screen (`CLS`, `DRAWRM`) marks all
  11 entries of `STCUR` as not shown and all patterns free (`STRCLR`), so
  every stamp goes on again, also when the same room is drawn again
  after the wall flash (`test/test_wallbump.py`; `test/test_bomb.py`
  puts the bomb down and checks it stays).
- The bulletproof door (object type 60h, `vd0b`): the PC's picture 8
  (glyphs 6Eh, 70h, 70h, 70h: a small cap over a thin magenta bar, 32
  pixels tall) as stamp `STBPD`, at the top of its cell like a closet.
  Before, the TI drew nothing there (only its blocking worked).
- After each pass of the main loop, `TIUPD` (bank 0) rebuilds the sprites
  from the live room (`C_V597`): the player and guards (type 1xh). Each
  character's picture is the one the PC would draw (see Characters).
- Passes: the PC's column of pass boxes left of the room is on the tile
  row above the room (`TIPASS`, called by `print_passes` and `DRAWRM`):
  columns 0, 2, 4, 6, 8 show passes 1-5 when the player has them, as a
  white box with the number (patterns 238-242, from the font;
  placeholders).
- Handing over a pass or money (`bribe_guard`): the pass box or '$' box
  shows on the player as the PC draws it (16 pixels right of and 16
  down from the cell's corner) for a second (`TIBADG`; a white sprite,
  patterns 56-61, the number or '$' centered in its box and 1 pixel
  lower, over a black block,
  pattern 62, so the number reads
  over the player; both first in the sprite list so they always show).
- The gunshot: the PC's "bang" (glyph 71h) where the PC draws it, by
  the gun (offsets v8b6 and v8c2 by the gun direction), for one PC timer
  tick (`FLSHON`, `FLSHOF`; sprites 0 and 1, cyan and magenta, patterns
  54-55).
- Walking into a wall or an explosion (`screen_garbage`): the PC XORs
  ROM noise over the screen; the TI XORs the 768 tile names with the
  first 768 bytes of bank 1 (`SCRGRB`, objects.asm), so the screen
  fills with stray tiles, and a second call puts it back, as on the PC
  (Greg, Nov 2026).
- After walking into a wall (Nov 2026), `REFRSH` undoes the flash with a
  second XOR (`SCRXOR`: no sound, every register kept, so the game state
  stays as the PC's) instead of clearing the screen and drawing the room
  and its objects again: 0.36 s from the flash to the next turn instead
  of 0.8 s in room 60. The game logic of the PC's redraw still runs.
  `test/test_wallbump.py` checks that every name and stamp pattern comes
  back.
- Characters jump a whole cell a step, as on the PC (Greg, Nov 2026).
  The sprites are rebuilt from the game's live state and written every
  video frame (`FRMUPD`: `BLDSPR`, `PUTSPR`) while the room shows
  (`LIVE`, `>B0EC`, set by `TIUPD`, cleared by `CLS` and the
  pictures), so a guard shows in its new cell as soon as it moves, as
  the PC draws it, not after the whole pass, and the order turns (see
  Characters).
- The pass numbers and messages move to the rows below the room.

## Joystick

- Joystick 1 (keyboard column 6) as the PC's game port (`JOYINI`,
  mainloop.asm). The stick's position becomes the PC's position 0-8 (the
  q w e d c x z a s keys; 8 = centered). The TI joystick has one button:
  fire + a direction aims the gun (9-16: the i o p ; / . , k keys), fire
  with the stick centered shoots (19h). Holstering stays on the
  keyboard.
- As on the PC, pushing the stick up turns the joystick on
  (`codeModify` = 72h). Until then a centered stick reads 4, what the PC
  reads with no game port, so a game without the joystick runs exactly as
  the Rust port's. As on the PC, a change of position is acted on once.
- `test/test_joystick.py` checks it (the headless TI has joystick 1 as
  keys `J1UP`, `J1DOWN`, `J1LEFT`, `J1RIGHT`, `J1FIRE`).

## Text and keyboard

- The status rows (PC rows 21-24, TI rows 20-23) are kept whole in a
  40-column copy (`SHADOW`, `>AF60`) and redrawn on every character
  (`STREND`, text.asm) so they fit 32 columns with the same words: a
  line stays in place (PC column - 4) when it fits there, moves left
  just enough when it does not, and a line longer than 32 wraps at a
  space onto the next row (for example message 55h and "Load too heavy,
  swap with item (1,2,3)", printed from column 0).
- "You were blown up in the explosion !" (36 characters, on a cleared
  screen) is word-wrapped onto two rows (`TIMSGC`).

- Text: the original prints on a 40 x 25 grid; the TI shows its rows 21-24
  on tile rows 20-23, 4 columns to the left (status line and guards'
  phrases below the room). The font is the PC's 8x8 font (patterns
  64-159), white on black for now.
- Keyboard: the TI keyboard is scanned and each new key press is queued as
  the PC key code the game expects (lowercase letters, Return, space).
  FCTN+9 (BACK) is Esc; SHIFT+; is ':'. The manual's Ctrl-T (use the
  tool kit: force a locked closet, or work on an alarm box) and Ctrl-K
  (use the keys on an alarm box) are CTRL+T or FCTN+T and CTRL+K or
  FCTN+K (either hand, Greg, Nov 2026): they send the PC's codes 14h and
  0Bh. (In a web browser, Ctrl+T may open a new tab; FCTN+T works.)
  `test/test_ctrlkeys.py` checks the codes queued; `test/record_traces.py
  toolkeys` checks the tool kit and keys routines against the Rust port.

## Characters

- Each character (the player, guards, SS men) uses up to 6 sprites of
  16x16 pixels, one color each.
- Pictures follow the PC: the player's head, body and legs follow the
  way he walks (standing, or one of the walking poses), his gun the way
  it points (none while holstered, `gunDir` 0 at the start). A guard's
  head, body and legs follow its direction, its gun its gun direction;
  the Fuehrer in room 3Ch has his own head. `tools/convert.py` renders
  every such picture (139) into sprite layers in banks 27-30 (212 bytes
  each); `PLYV` and `GRDV` pick one by direction and gun direction.
  With the dagger in hand (`v4d9`) the player's arm is the PC's dagger
  glyphs (`v6f5`, `v700`, loc_110): `PLYV` entries 121-241.
  Each character group (0 the player, 1-8 the room's slots) owns
  sprite patterns 6g-6g+5, and `SETVAR` copies a picture into them
  (from the scratchpad, `LDSRC`) only when it changes.
- A character picture is 24x24 pixels with 3 colors (body, head and legs,
  gun and shoes). Each color layer gets one sprite, or two when its rows
  span more than 16 lines.
- Guards are two colors (Greg, Nov 2026): pants cyan as on the PC, gun
  and feet white instead of magenta. So a guard needs at most 2 sprites
  on a scan line, and two side by side fit the TI's 4 a line without
  flicker. Each color's 16-line bands are placed so the fewest sprites
  share a scan line (`char_layers` in tools/convert.py); the player
  keeps 3 colors (3 a line). 6 sprites at most a character (patterns
  6g to 6g+5).
- 32 sprites cover the player and 7 characters at once.
- The 4-sprites-per-line limit: the sprite table is written every video
  frame at the vertical blank (`FRMUPD`, `PUTSPR`). The pass or money
  box comes first, then the characters, whole characters taking turns
  being first (the player too), so a character that is dropped on a
  line flickers as a whole and every character gets its turn (Greg,
  Nov 2026). A player always first was tried: a guard beside him then
  lost the same part on every frame.
- The turns move on only when the VDP reported a fifth sprite on a line
  (status bit >40; the wait loop `TTICK` keeps that report in `VSTAT`,
  since reading the status clears it), one character a frame, so with
  no crowded line the order stays and nothing flickers (Greg, Nov 2026).
- Speed (Greg, Nov 2026): `FRMUPD` first writes the list built the
  frame before, so the writes fall in the vertical blank (4.3 ms, 2 us a
  byte, per the TMS9918A data); then it scans the keys, then builds the
  list for the next frame, only when something it shows changed
  (`CHGCHK` compares the player's room, cell, directions and dagger and
  each slot's type, cell and directions with `SIG`). `PUTSPR` copies the
  attributes with `PSCOPY`, an unrolled loop kept in the scratchpad
  (`>8360`, 16-bit memory, no wait states for its fetches), the VDP data
  port in R15. Each byte still takes over 8 us, so the VDP keeps up
  while it draws too.
- Two sprite tables (Greg, Nov 2026): `PUTSPR` writes the table not
  shown (`>1B00` or `>1B80`), then shows it with one write to register 5
  (`SATSH` holds the one shown), so the VDP never reads a table half
  written. The gunshot flash, `CLS` and the pictures write the table
  shown; `TILESU` goes back to table A.
- Lag counters (Greg, Nov 2026), readable in the Classic99 debugger:
  `MISSED` (`>B0E6`) video frames missed in the game's room (`FRMUPD`
  reads the timer, 781 counts a frame), `LATE` (`>B0E8`) PC ticks the
  game fell more than a tick behind. `tools/qa.py --perf` estimates the
  same from the listing's cycle counts.
- The siren (`CHKALM`): the PC's loop only counts, so on the TI its
  rounds are video frames waited with `FRMW`, which serves each frame
  (keys, sprites, the sound's frame count): the sprites keep moving while
  the alarm sounds. The fire key is checked as often as on the PC.
- `LOCPRT` clears both status lines, text rows 22 and 23, as the PC's
  put_sprite there does, so a new message replaces the guards' words
  (ALERT !).
- More speed (Greg, Nov 2026): `FRMUPD` scans the keyboard every other
  frame (a key press lasts longer than 33 ms); `CHGCHK` compares two
  instructions a byte and copies only after a change; `FRMCHK` serves a
  video frame that has begun between objects' turns (`L99L`), so the
  keys and sprites keep going while several guards take their turns.
- Sound priority (Greg, Nov 2026): a tone (`SNDTON`: the lock's click,
  the siren) sets `TONEON` (`>A228`) until the sound ends; footsteps
  (`SPKSHT`) wait while it is set, so they never cut or cover the lock
  being picked. (Silencing the noise for a tone was tried: it cut the
  gunshot's noise, leaving only its beeps.) The sound's frames (and
  `PRIOFR`) are counted wherever a video frame is served: the waits
  (`TTICK`, `FRMW`) and `FRMCHK` (Nov 2026: on MAME the game is often
  late, `FRMCHK` took the frames and `TTICK` saw none, so a footstep's
  1-frame noise hissed on for up to a second). `SGQ` is cleared at
  start-up (MAME's memory starts with junk there), and `TOWE` at each
  game's start (`NGPREP`; junk there held the player still for up to 14
  seconds after D).
- The generals' Heil (Greg, Nov 2026, TI only): in room 3Ch the PC's
  seven officers say Heil about once a second (each salute is two Heils
  on the next two turns, and a new one almost always starts at once).
  On the TI each Heil waits at least 3 s (55 PC ticks, `TCOUNT`) after
  the one before (`V455A`, officers.asm; `HEILT`, `>B3FE`, cleared by
  `NGPREP`). In MAME the room runs behind the PC timer, so they come
  about every 5 s. The TI no longer matches the Rust port in that room.
- Room changes (Nov 2026): `LOC312` stops the sound (`SNDOFF`) as the
  player leaves a room. The room change serves no video frames, so the
  last step's noise hissed on (about 0.2 s) until the next room was
  drawn; the PC's step is a short click.
- Guards' footsteps (Greg, Nov 2026): with more than 2 guards in the
  room (type 1xh objects in the live room), the guards' steps make no
  sound (`LOC452`); the player's steps always do.
- Voices and the game's pace (Greg, Nov 2026): the game stops while a
  voice plays (about 0.4 s). `VOXTIM` (sound.asm) counts the voice's
  time, up to 5 PC ticks, as passed: `TTICK` makes up to 5 ticks (it
  used to drop anything over 1), so the waits after it end at once and
  the guards keep the PC's pace instead of falling behind. Every voice
  plays, as on the PC (leaving out shouts right after another voice was
  tried and dropped, Greg, Nov 2026: guards lost words such as
  "Ausweis").
- Voices and the objects (Nov 2026): before a voice plays, `GALERT`
  brings the room's stamps up to date (`STUPD`, when `LIVE`), so the
  generals in room 3Ch salute as they say Heil, as on the PC (the
  second `GALERT` of a pass played it before the pass's `TIUPD`).
- The bomb's time (Greg, Nov 2026): as on the PC, the bomb's fuse runs
  from when it is picked up (999 passes, about 9 minutes), and it blows
  up even if never set. The PC shows TIME / BOMB / the count in the left
  margin, which the TI screen lacks; `TIBOMB` (text.asm) shows
  "BOMB nnnn" at the right of the first status row instead, and clears
  it when the bomb is gone.
- Walking into a wall flashes the screen without the crash sound: with
  `SGQ` set the crash routine still runs (it moves the PC's noise
  generator, game state) but `SNDTON` and `SNDNOI` stay silent;
  explosions keep the sound (Greg, Nov 2026).
- Only guards the PC has drawn are shown (`GVIS`, `>B400`): `LOC452`
  sets a slot's word, `SUB135` (the erase) clears it, `LOADRM` clears
  them all; a guard that left the room or was erased stays hidden. Measured on the headless TI (the listing's cycle
  counts, plus wait states): `FRMUPD` about 15,700 cycles with the
  player alone and 21,600 with 7 characters, of 50,000 a frame.
- Bullets are not shown, as in the original.

## Memory

- The original program's memory layout is kept, so the state compares
  byte for byte with the Rust port:
  - the first 8 KB of its code segment (variables and tables) are at
    `>2000 + offset` (names in `src/gen/sym.asm` start with `C_`),
  - its 900h segment (the bunker, 64 rooms of 256 bytes) is at
    `>C000 + offset`,
  - words keep the original little-endian byte order.
- Read-only tables above the first 8 KB are copied into bank 0
  (`src/gen/tables.asm`).
- RAM map:

  | Address | Contents                                         |
  |---------|--------------------------------------------------|
  | `>2000` | Original code segment `0000-1FFF` (variables)    |
  | `>8300` | Workspace registers                              |
  | `>8380` | Bank access routines (run from the scratchpad)   |
  | `>A000` | Sprite attributes (32 x 4 bytes)                 |
  | `>A080` | Stack (R10, grows down from `>A100`)             |
  | `>A100` | Horizontal wall table (10 x 10 bytes)            |
  | `>A180` | Vertical wall table (11 x 9 bytes)               |
  | `>A200` | Room shown, room address, sprite count           |
  | `>C000` | The bunker: 64 rooms x 256 bytes (16 KB)         |

- Cartridge banks:

  | Banks | Contents                                              |
  |-------|-------------------------------------------------------|
  | 0     | Start-up, screen, bunker builder, random numbers      |
  | 1     | Game logic, screen calls                              |
  | 2     | Text, messages, objects (stamps), sound, keyboard     |
  | 3     | Player actions, the guard's turn, room redraw, room exits |
  | 4     | The officers, new guards, the main loop               |
  | 5     | Searching, closets, dragging bodies                   |
  | 6-13  | The 64 KB random number table                         |
  | 14-17 | The original data segment `0000-6FFF` (read-only)     |
  | 18-19 | `optiona.dat`: the template for new bunkers           |
  | 20-21 | `optionc.dat`: the bunker for menu option C           |
  | 22-24 | The original code segment (start values)              |
  | 25-26 | The voices                                            |
  | 27-30 | Character pictures (sprite layers, 139)               |
  | 31    | Object stamp tiles                                    |
  | 32-35 | Title and end pictures (patterns, colors)             |
  | 36-63 | Copies of bank 0                                      |

- Code in bank 0 disappears while another bank is selected, so the bank
  access routines run from the scratchpad.
- `build.sh` writes the emulator files: `BCW2D_99er/BCW2D_8.bin`
  (Classic99, JS99er) and `BCW2D_MAME/BCW2D.rpk` (MAME, board type
  `paged378`). Free banks hold a copy of bank 0 so the cartridge starts
  from any bank (Classic99 powers up in the last one).
- The cartridge starts at the title screen. The room browser (N, P, A) is
  still in bank 0 for the tests, which start it at `FRAME` after start-up
  reaches `BOOTED`.
- xas99 works out expressions strictly left to right (`>2000+64*8` is
  `(>2000+64)*8`), so write constants already worked out or with
  parentheses.
- The original's tables of code addresses (object drawing, leaving a
  room, the guard's turn) are kept as data; `CALLCD` looks the address
  up in `CODEMP` and calls the TI routine through a FARCAL stub in RAM
  at >A230 (`CCSTUB`), so the routine can be in any bank.
- Calls: R10 is the stack pointer. A routine that calls others pushes R11
  and pops it before returning.
- Variables above the first 8 KB of the code segment that the game writes
  (sound state, the message queue, alarm and guard counters, a few flags)
  are packed into 13 clusters at `>B000` and keep their names
  (`src/gen/sym.asm`). They get their start values at start-up.

## Translated game code

- Each Rust routine becomes a TI routine with the same logic, named after
  it (`decode_bcd` is `DECBCD`, `sub_24` is `SUB24`).
- Registers: R1-R6 stand for the 8086 registers AX, BX, CX, DX, SI, DI.
  Their low bytes (AL, BL, CL, DL) are at fixed scratchpad addresses
  (`AL`, `BL`, `CL`, `DL`); the high bytes are the registers' own high
  bytes. A Rust parameter named `al` or `ah` is passed in AL or AH.
- R0, R7-R9 and R13-R15 are scratch; R10 is the stack; R12 is for CRU.
- Screen, sound, and keyboard calls (`src/screen.asm` and later files)
  keep every effect the original has on the game state and registers
  (positions, pointers, the cursor) and do the TI output separately, so
  the state stays identical to the Rust port's. The CGA screen contents
  are not part of the compared state.

## Random numbers

- As in the original: while a game is being set up, random bytes come
  from the data segment at `rndPtr`; during play they come from a 64 KB
  table at the seed. On the PC that table was the BIOS ROM; the TI uses
  the Rust port's fixed stand-in (`bios.rs`, `rom_f800`), so bunkers
  match the Rust port exactly.

## Menu and saving

- Menu options as in the original: A and B start a new game with a new
  random bunker built from `optiona.dat`, C plays the fixed bunker in
  `optionc.dat`, D resumes a saved game.
- Option E from the Rust port (a custom bunker) is left out.
- The title and end pictures are the PC's own (the Rust port's
  `logo.bin`), pixels 1:1 (not scaled, so the lines stay sharp), the
  256 columns in the middle of the 278-pixel drawing (11 trimmed each
  side; Greg, Nov 2026), each 8-pixel row
  in its two most used colors (`bitmap_picture` in tools/convert.py;
  banks 32-35, patterns then colors). The build writes them to
  `data/pictures/title.png` and `end.png` (256 x 192, TI colors) when
  those are missing, and builds from those files when they are there,
  so Greg can edit them (each 8-pixel row keeps its two most used
  colors). They show in the TI's bitmap mode
  (`PICON`, `PICWT`, `PICOFF`), which needs the video memory a saved
  game is kept in: while a game is saved the title is text ("BEYOND
  CASTLE WOLFENSTEIN 2D") and the end picture is left out (Greg, Nov
  2026). The title waits about 5.5 seconds for Return, like the PC,
  then plays the demo; the end picture (after a win) the same, then the
  telegram.
- Esc on the menu resets to the TI-99/4A title screen.
- The end-of-game telegram (won or failed: two PC messages laid out for
  40 columns) is shown on one page, the same words reflowed for 32
  columns by `TIWRAP` (text.asm): line breaks become spaces, and three
  line feeds in a row start the bottom row ("Press return"). Return goes
  back to the title.
- Ctrl+C (the PC's monitor palette switch) is left out, and so is the
  menu line about it.
- The menu is rewrapped for the TI's 32 columns (`TIMENU` in start.asm),
  with the same options and meaning:

      Skill level:
       <skill name>

      Select option by letter:

       A) New game with a new bunker,
          keep current skill level.

       B) New game with a new bunker,
          skill level one.

       C) New game with same bunker.

       D) Resume game in progress.     (only with a saved game)

       E) New game, custom bunker.     (only with a custom bunker)

       Press ENTER to begin...

                 Press H for help
                 Press I for info

  The skill name and "Press ENTER to begin..." (the PC's message, with
  the TI's key name, same length) still go through the original print
  routine. H shows a help screen (`TIHELP`): the manual's game control
  keys with the TI's keys, one per line, key at the right (Greg, Nov
  2026); any key goes back to the menu, with the box and the Press ENTER
  line again if an option was picked. "Skill level:" and "Select
  option by letter:" are light blue (cyan, TI color 7), and I shows the
  info screen (`TIINFO`): Greg's text about the port and Silas S.
  Warner, the first line, Silas S. Warner and the first Castle
  Wolfenstein light blue, Press any key at the bottom; any key goes back
  to the menu (Greg, Nov 2026). Both are drawn by `TXLIST` (info.asm,
  bank 1; the telegram's way of coloring characters). The selection box is 32 columns wide, drawn
  with the font's `+`, `-` and `|` as placeholders until Greg designs box
  art. A-D also work as capitals (Alpha Lock).
- Saving keeps the game in memory until the TI is turned off: Esc saves
  and returns to the title, D resumes. The PC writes the 16 KB bunker to
  a file; the TI packs it (`src/save.asm`, the same packer as
  `tools/pack.py`) into the memory left over:
  - RAM `>A454`-`>AF5F` and `>B450`-`>BFFF`
  (`>AF60`-`>AFFF` holds the status rows' 40-column copy, see Text)
  - video memory `>2800`-`>37D7`, free because the three screen thirds
    share one color table (VDP register 3 = `>9F`). (Until Dec 2026 they
    also shared one pattern table and `>0800`-`>17FF` held part of the
    save; see Display.) Patterns 160-255 are for the closet, body, desk
    and door-bar art, next to the 64 wall tiles and the 96 font tiles.
  In all 9,876 bytes. Bytes `>51`-`>7F` of rooms 1-63 are never used by
  the game (only the room load and save copy them; zeros in every
  bunker but the demo's), so `PACK` leaves them out (`SQZ`,
  mainloop.asm: the bunker squeezed in place to 13,423 bytes) and
  unpacking puts zeros back (`UNSQ`); `tools/pack.py` does the same.
  Played bunkers pack to about 8.8-9 KB in about 2 seconds. Saves from
  before Dec 2026 can't be read (the test disks were written again). A magic word (`>B5C2` at `>A240`), the packed length and a
  checksum tell whether a save is there. If a bunker does not fit, the
  bottom line shows "Not saved" and the game goes on (the older save is
  gone then, since packing writes over it).
- The packed format: a byte below `>80` is followed by that many plus 1
  literal bytes; a byte `>80` or more is a copy of 3-10 bytes (bits 4-6
  plus 3) from 1-4095 bytes back (bits 0-3 and the next byte). Matches
  are found with a 256-entry table of 3-byte hashes.
- After saving, the screen shows "Game saved ..." and "Press spacebar to
  restart." (the PC's message, placed for 32 columns).
- Disk (`src/disk.asm`, Greg, Nov 2026): at start-up `DLOAD` looks for a
  disk controller (a card at CRU >1000->1F00 with a DSR named DSK1). If
  there is one and no game is saved in memory, it reads the first 3
  records of `DSK1.BCW2DSAVE` (the start of the packed game) into the
  save memory and sets `SVDISK`; no disk or no file just means no saved
  game. The menu then unpacks only the game's variables from that start
  (`LOADHD`, the first >F4 bytes, no checksum), so it shows D and the
  skill level with no disk wait; D reads the whole file (`DREAD`, via
  `CHDSK` in start.asm) before resuming, and if that fails, the menu
  comes back without D (Greg, Nov 2026: no disk wait for the menu). When Esc saves, `DSAVE` also writes the file and the
  screen says "Game saved to disk ..."; if that fails (no disk,
  write-protected, full): "Disk error, saved in memory only". Without a
  controller: "Game saved ...". The file is INTERNAL FIXED 128,
  sequential: packed length, checksum, then the packed bytes.
  The controller keeps video memory >37D8->3FFF and works in the
  scratchpad, which the game uses for other things, so each disk use
  blanks the screen, keeps the scratchpad in `HASHT`, runs the
  controller's power-up routine again, puts the PAB and record buffer in
  the name table, and puts the scratchpad back. The save memory's last
  video part ends at >37D7 for this. `DLOAD` runs before the sprite
  patterns are loaded. `test/test_disk.py` checks it with a pretend
  controller (files kept in Python).
- Custom bunker (Greg, Nov 2026; the Rust port's optionz.dat and menu
  E): `data/optionz.dat` (16 KB, from the BCW Editor), if there when
  building, goes into two cartridge banks (`OPTZBK`, 0 when none);
  `DSK1.OPTIONZ` (INTERNAL FIXED 128, 128 records), if there at
  start-up (`DLOAD` notes it in `ZDISK`), comes first. Either one shows
  "E) New game, custom bunker." on the menu (TI row 15, its box rows
  14-16; "Press ENTER to begin..." moves to row 18). E plays it like C
  plays optionc.dat (copied to the bunker at 900:4); if the disk can't
  be read then, the cartridge's copy, else the menu again.
  `tools/optionz_disk.py optionz.dat [DISK.dsk]` puts it on a disk image
  (default `BCW2D_99er/BCW_MAP.dsk`; other files on it stay).
- The exit door's sign (Greg, Nov 2026): the PC draws the door glyph
  (55h) in the door's cell, and `sub_19` draws the stairs sign over it
  (6Ah up when the next room's number is lower, 7Bh down), 15 passes
  after the door opens (`sub_20`, which draws the door again). The TI
  keeps which one shows in `DSIGN` (0, >6A, >7B; reset when the room is
  drawn) and the door's stamp entry uses `STDOOR`, `STSGUP` or `STSGDN`.
- Title (Greg, Nov 2026): the title picture waits 30 seconds for Return
  (any other key starts the 30 seconds again) before the demo; the text
  title (shown while a game is saved in memory only) the same. A game
  saved on DSK1 too (`SVDISK` = >B5C2, set by `DLOAD`/`DSAVE`, cleared by
  `PACK`) no longer keeps the picture away: the picture uses the save's
  video memory (`SVMAG` cleared); its RAM part, the start of the stream,
  stays, so the menu reads the variables from it and D reads the save
  from DSK1 again. After any disk use `DEND` loads the fixed sprite
  patterns again (`SPRINI`) and marks the character pictures as not
  loaded, since the controller wrote over >37D8->3FFF.
- The win (Greg, Nov 2026): reaching room 1 with the bomb set in room
  60 but not gone off yet, the end picture shows with the bomb's sound:
  the PC's `blast` sound (the same as the powder kegs: 10 crash bursts)
  with no screen flash (`BLASTQ`, actions.asm; `SCRGRQ`, objects.asm:
  `screen_garbage`'s timing with the screen left as it is; Greg, Nov
  2026). The win's save clears the rooms first (the next game builds or
  copies its own bunker), so it holds only the variables and packs to a
  few KB, which writes to the disk in a few seconds (Dec 2026).
  The telegram's last row reads PRESS ENTER TO SAVE AND CONTINUE
  (32 columns); Return saves the game (`WINSAV`, exits.asm): the new
  skill level and nothing to resume (resumeGame 0), in memory and to
  DSK1, with the screen off (the disk uses the name table; no disk or a
  disk error: memory only), then the title. The menu then shows A, B
  and C. The
  win telegram is laid out for 32 columns in capitals (`WINTEL`,
  `WINTXT`, telegram.asm in bank 4, Greg's wording and colors): TOP
  SECRET centered in red (TI color 8), FROM ALLIED HEADQUARTERS: and
  the last row in cyan (7, the game's light blue), the rest white; a
  colored character gets a pattern of its own from 160 on (the stamps'
  patterns, free on this screen).
  Then each sentence on its own rows ending in -STOP-, a blank row
  between them, PRESS ENTER on the last row. The losing telegram is
  still the PC's text reflowed (`TIWRAP`).
- The skill level (Greg, Nov 2026): five levels, menu messages 60h-64h:
  Resistance fighter, Allied intelligence agent, Top secret operative,
  Master saboteur, Elite strike force spy (the manual's "????"). A win
  raises it by one (`ENDGM`; at Elite strike force spy it stays). The
  PC lost the new level: the title resets the variables and the menu
  reloads them (from the saved game, or the bunker's), and loc_347 (A,
  B) ends by loading the new bunker's. On the TI `SKLOK` (`>B3FA`,
  `>A5` and the level) keeps the current level: set as each game starts
  from the menu (`NGX`, not the demo) and by a win; the menu shows it
  (the first menu after power-up: the saved game's), A keeps it (the end
  of loc_347 keeps it, `RESETV`), B sets level one, D resumes the saved
  game's. After a win, Return on the telegram goes to the title, then
  the menu, as on the PC.
- Leaving the demo (Greg, Nov 2026): Return or Esc (FCTN+9; Alt+9 in
  MAME) goes straight to the menu (`KYBDJS`: `LOC8` with Return). The
  PC's Esc restarted the program, which on the TI meant the disk check
  and the 30-second title again.
- Test maps: `tools/bunker_map.py [DISK.dsk] [OUTDIR]` draws each floor
  of a saved game's bunker (walls, guards, closets, doors), laid out by
  the rooms' exits, with the shortest way from the player's room to
  room 1 in yellow (default BCW2D_99er/BCW_FINAL.dsk, maps in
  BCW2D_99er/maps).
- Debug copy (FCTN+D on/off, `DBGMIR` in help.asm): for JS99er's
  debugger, which shows only the scratchpad: each frame the shown sprite
  table (y, x of sprites 0-23) goes to >8320->834F, the room's 8 slots
  (type, cell) to >8350->835F, and at >83A0: the room shown, the game's
  room and the player's cell, CHN, CHST 0-7, GVIS 0-7, ROT, SATSH/>80.
- Sprite table swap timing (Greg's ghost guards, Nov 2026): the shown
  sprite table changes (one register write, `PUTSPR`) only near the start
  of the vertical blank. Swapped later, the VDP shows the old table above
  that scan line and the new one below, so a guard who moved shows twice
  or cut in two. `VBTIME` (bank ALL) times each frame found: within 1.4 ms
  of a look that saw none, it began just then (`VBT`); otherwise (the game
  was busy, e.g. `FRMCHK` between guards) its start is worked out from
  `VBT` (782 timer counts a frame) and, more than 2.3 ms in, `SPRLAT`
  makes `FRMUPD` leave the swap for a later frame. TI display only.
- Sound priority (Greg, Nov 2026): the lock's click turns the noise
  channel off and keeps the guards' footsteps quiet for 20 video frames
  (`PRIOFR`); a gunshot keeps them quiet for 8, so a footstep can't cut
  it short. TI sound only: the game state is the same.
- Building a new bunker takes about 270,000 instructions (estimated 2 to 3
  seconds on a TI).

## Game speed

- The game waits for the PC timer (18.2 Hz) about 10 times per pass of
  the main loop, so a step takes about half a second, as on the PC.
  `TTICK` (shared by all banks) keeps that time with the TMS9901 timer
  (46875 counts a second, `TINIT` starts it at power-up): each tick ends
  2575 counts after the one before, so the time the TI spends on the
  game's own work is counted in, not added on top (more than two ticks
  behind, it starts counting again from now). The sound's length is
  still counted in 60 Hz video frames.
- No lag (TI only; the game state stays the same as the PC's): the
  keyboard is scanned every video frame while the game waits
  (`FRMUPD`), so no key press is lost. Of a pass's two 5-tick waits
  (`NOALM`), the first ends as soon as a key or joystick 1 asks for
  something, and the second, just before the step, is put off until
  after it. `TOWE` (`>A22A`) counts the ticks still owed, so steps stay
  10 ticks (about 0.55 s) apart, as on the PC: holding the stick walks
  at the PC's pace, and a step comes within a few frames of the press.
  In QA runs (`tools/qa.py` sets `QAMODE`, `>B0FE`) both waits are the
  PC's five ticks, so the game reads the keyboard exactly as often as the
  PC and the two can be compared read by read.
- The headless TI emulates the timer at its own speed (300,000
  instructions a second, a video frame every 5,000).

## Sound and speech

- The guards' voices play on the sound chip, not the Speech Synthesizer
  (Greg: better without it). `tools/convert.py` reads
  `data/voices/voice0.wav`-`voice6.wav` (any format ffmpeg reads); for a
  voice with no file it uses the PC version's Sound Blaster sample from
  the Rust port (`sb1.bin`, `sb2.bin`, 22222 Hz). Each becomes 4-bit
  samples at 6000 Hz, two per byte: the level of each sample becomes the
  nearest chip volume (2 dB steps), the loudest sample at full level. Quiet ends are trimmed; at most 8 KB
  (2.7 s) a voice. The voices go into banks 25-26, each inside one
  bank; the last bank keeps a copy of bank 0 for start-up.
  - Voices: 0 a death scream, 1 "Stop!", 2 "Heil!", 3 "Come here!",
    4 "Your pass!", 5 "Alert!", 6 a second death scream.
  - `VOICE` (shared by all banks) plays one where the PC plays its
    sample (`GALERT`): channel 1 is set to an ultrasonic tone and its
    volume follows the samples. The player runs from the scratchpad
    (`>8320`), because the voice's bank replaces the program while it
    plays; it keeps every register, so the game state is unchanged. The
    game waits until the voice ends, as the PC waits for its sample.
  - The playback speed is set by `VOICE_DELAY` in `tools/convert.py`
    (20, about 6000 Hz); tune it by ear in an emulator.

- The TI sound chip (`>8400`) plays what the PC speaker plays, hooked
  where the game asks for a sound (the speaker pulses themselves cannot
  be followed): `SNDTON` tones on channel 1 for speaker_high/low (pitch
  mask x 4 + 40h, an octave lower for low), `SNDNOI` white noise for
  footsteps (1 frame) and shots and crashes (6 frames), and the alarm
  bell as the PC speaker rings it: a tone of about 10000 / v18d1 Hz
  (divider v18d1 x 11, 1023 at most), rising as v18d1 counts down. On
  the TI it rings on and off about once a second (8 PC timer ticks on,
  8 off, `TCOUNT`; Greg, Nov 2026). `TTICK` stops the sound when
  its frames run out.
- The TI has no Sound Blaster, so the game takes the original's PC-speaker
  paths (the `NOSB` flag is set at start-up, as with the Rust port's
  `--nosb`). Those paths keep state (a noise generator, click timing) that
  the TI follows exactly; the recorded Rust runs use `--nosb` too.

- Sound effects use the SN76489 sound chip (3 tones and noise).
- The German phrases are converted from the port's voice samples to LPC
  data and sent to the Speech Synthesizer.
- The original plays the speaker voices from 1-bit data in the data
  segment; the only state that leaves is where the data ends, so the TI
  keeps a table of those positions (`VEND`) instead of walking the data.

## Room browser (test build)

Until the game logic is in, N and P step to the next and previous room,
and A builds a new bunker (menu option A) and shows its start room.

## Verification

- `tools/ti99harness.py` runs the cartridge headless (TMS9900, TMS9918A,
  cartridge banks) without console ROMs and saves screenshots.
- Game state is compared with the Rust port's state dumps, the same way
  the Rust port was compared with the original program.
  `test/test_builder.py` builds new bunkers in both from the same state and
  compares all 16 KB.
- Routine by routine: `tools/oracle.py` builds a private copy of the Rust
  port that records the state before and after every call to the named
  routines during a scripted game. `test/test_oracle.py` loads each
  "before" state into the TI, runs the TI routine, and compares every
  variable, all 64 rooms, and the routine's output registers with the
  "after" state. `test/record_traces.py` does this for three random walks.

## Colors

The colors are placeholders matching the PC version (magenta walls, cyan,
white, and magenta characters). Final colors are chosen by Priglmeier.
