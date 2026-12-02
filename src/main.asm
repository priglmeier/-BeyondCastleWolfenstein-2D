*****************************************************************
* Beyond Castle Wolfenstein 2D
* TI-99/4A cartridge
*
* Milestone 3: new-game bunker builder (loc_347) and the random
* number source, translated from the Rust port (menu.rs, core.rs).
* Milestone 4: moving between cells and rooms (rooms.asm).
* The room browser stays: N/P = next/previous room, A = build a
* new bunker from optiona.dat (menu option A).
*
* Memory follows the original program: the first 8 KB of its code
* segment (variables and tables) live at >2000 + offset, and its
* 900h room buffer at >C000 + offset. Words keep the original
* little-endian byte order so the state compares with the Rust port.
*
* Calls: R10 is the stack pointer. A routine that calls others
* pushes R11 (DECT R10 / MOV R11,*R10) and pops it before RT.
*****************************************************************

       COPY "gen/sym.asm"
       COPY "gen/banks.asm"

VDPWD  EQU  >8C00              VDP write data
VDPWA  EQU  >8C02              VDP write address / register
VDPST  EQU  >8802              VDP status
WS     EQU  >8300              workspace
R0LB   EQU  WS+1               low bytes of R0-R2
R1LB   EQU  WS+3
R2LB   EQU  WS+5
FARRAM EQU  >8380              bank access routines (copied here)

* 32 KB RAM
CS     EQU  >2000              original code segment 0000-1FFF
SABUF  EQU  >A000              sprite attributes (32 x 4 bytes)
STACK  EQU  >A100              stack (grows down from here)
HWT    EQU  >A100              horizontal walls: 10 rows x 10 columns
VWT    EQU  >A180              vertical walls: 11 rows x 9 boundaries
ROOMNO EQU  >A200              room shown, 0-63
CURBAS EQU  >A202              address of the room shown
NSPRT  EQU  >A204              sprites in use
ROT    EQU  >A206              sprite rotation start index
KEYPRV EQU  >A208              key held in the last frame
CURBNK EQU  >A20A              bank select address of the code bank in use
TICUR  EQU  >A20C              text cursor: row (high byte), column
KQHEAD EQU  >A20E              key queue: head and tail (0-15)
KQTAIL EQU  >A20F
KQBUF  EQU  >A210              16 key codes
KPREV  EQU  >A220              keys down at the last scan (6 columns)
S9     EQU  >C000              original 900h segment: 64 rooms x 256 bytes
FCF    EQU  >B0F0              8086 flags returned by game routines:
FZF    EQU  >B0F1              carry, zero, sign (0 or 1)
FSF    EQU  >B0F2

NTAB   EQU  >1800              name table
SATAB  EQU  >1B00              sprite attribute table A (register 5 = >36)
SATB   EQU  >1B80              table B (register 5 = >37): PUTSPR writes the
*                              one not shown, then shows it (SATSH)
SPTAB  EQU  >3800              sprite pattern table
WALLCL EQU  >D1                wall color: magenta on black

*****************************************************************
* shared segment: at the same address in every code bank
*****************************************************************
       BANK ALL,>6000
       BYTE >AA,>01,>00,>00
       DATA 0                  power-up list
       DATA PROGS              program list
       DATA 0                  DSR list
       DATA 0                  subprogram list
PROGS  DATA 0                  next program
       DATA START
       BYTE 6
       TEXT 'BCW 2D'
       EVEN

* the console may start us in any bank: first the 32K check (bank 4,
* help.asm MEMCHK), then bank 0
START  CLR  @>6008
       B    @MEMCHK
START0 CLR  @>6000
       B    @MAIN

* HALT: test harness return point
HALT   JMP  HALT

* FARCAL: call a routine in another code bank:
*        BL   @FARCAL
*        DATA routine, bank select address (>6000 + 2 x bank)
* Keeps all registers except R13 and R14.
FARCAL MOV  *R11+,R13          the routine
       MOV  *R11+,R14          its bank
       DECT R10
       MOV  R11,*R10           return address
       DECT R10
       MOV  @CURBNK,*R10       the caller's bank
       MOV  R14,@CURBNK
       CLR  *R14
       BL   *R13
       MOV  *R10+,R14
       MOV  R14,@CURBNK
       CLR  *R14
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* VDP helpers
*---------------------------------------------------------------
* VWADR: set the VDP write address to R0
VWADR  ORI  R0,>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       RT
* VWTR: write VDP register: R0 = >8r00 + value
VWTR   SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       RT
* VCOPY: copy R2 bytes from R1 to the VDP
VCOPY  MOVB *R1+,@VDPWD
       DEC  R2
       JNE  VCOPY
       RT

* constants every bank reads
ONE    BYTE 1
       EVEN

*---------------------------------------------------------------
* FRMW: wait for the next video frame and serve it (FRMUPD: the keys,
* the sprites; the sound's frame count), for waits that the PC spends
* counting (CHKALM's siren loop). Keeps R1-R13.
*---------------------------------------------------------------
FRMW   DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R13,*R10           (FRMUPD's key scan uses R13 and R14)
       DECT R10
       MOV  R14,*R10
       DECT R10
       MOV  R12,*R10           (TREAD uses R12)
FW1    MOVB @VDPST,R14
       JLT  FW2
       BL   @TREAD             no new frame yet: when we looked
       MOV  R13,@VCLT
       MOVB R14,R0             (a 5th sprite report: kept, see TTICK)
       ANDI R0,>4000
       JEQ  FW1
       MOVB R14,@VSTAT
       JMP  FW1
FW2    MOVB R14,R0
       ANDI R0,>4000
       JEQ  FW3
       MOVB R14,@VSTAT
FW3    BL   @TREAD
       BL   @VBTIME            in time to swap the sprite tables?
       BL   @FARCAL
       DATA FRMUPD,>6000
FW3B   MOV  @PRIOFR,R14        the footsteps' quiet time
       JEQ  FW3A
       DEC  @PRIOFR
FW3A   MOV  @SNDTMR,R14
       JEQ  FW4
       DEC  R14
       MOV  R14,@SNDTMR
       JNE  FW4
       BL   @SNDOFF
FW4    MOV  *R10+,R12
       MOV  *R10+,R14
       MOV  *R10+,R13
       MOV  *R10+,R11
       RT
* FRMCHK: when a video frame has begun, serve it (as FRMW), without
* waiting: for long stretches of the game's work (every object's turn,
* PRTBMB), so the keys and sprites keep going between guards. Keeps
* R1-R13.
FRMCHK DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R13,*R10           (FRMUPD's key scan uses R13 and R14)
       DECT R10
       MOV  R14,*R10
       DECT R10
       MOV  R12,*R10           (TREAD uses R12)
       BL   @TREAD
       MOVB @VDPST,R14
       JLT  FCK1
       MOV  R13,@VCLT          no new frame: when we looked
       MOVB R14,R0             (a 5th sprite report: kept)
       ANDI R0,>4000
       JEQ  FW4
       MOVB R14,@VSTAT
       JMP  FW4
FCK1   MOVB R14,R0
       ANDI R0,>4000
       JEQ  FCK2
       MOVB R14,@VSTAT
FCK2   BL   @VBTIME            (often late here: see VBTIME)
       BL   @FARCAL            the sound's frames are counted here too:
       DATA FRMUPD,>6000       this frame is gone for TTICK (on MAME the
       JMP  FW3B               game is late, and TTICK saw none: a 1-frame
*                              footstep hissed on for a second, Nov 2026)

*---------------------------------------------------------------
* TI sound chip and timing (every bank calls these with BL)
*---------------------------------------------------------------
SOUND  EQU  >8400              TMS9919 sound chip
SNDTMR EQU  >B0EA              frames until the sound stops
SGQ    EQU  >B410              set: SCRGRB's crash sound runs silent (a wall)
VBT    EQU  >B42A              timer at the last vertical blank seen as it began
VCLT   EQU  >B42C              timer at the last look that saw no new frame
SPRLAT EQU  >B42E              set: this frame was seen too late to swap the
*                              sprite tables (FRMUPD leaves them for the next)
DBGON  EQU  >B432              set (FCTN+D): DBGMIR copies the sprites' state
*                              into the scratchpad each frame (help.asm)
SVDISK EQU  >B434              >B5C2: DSK1 has the saved game (the one in
*                              memory, if any); the menu reads it from there
PWINI  EQU  >B438              PICWT: the ticks it waits (again after a key)
DSIGN  EQU  >B430              the exit door's cell shows: 0 the door, >6A
*                              the sign up, >7B down (sub_19 over it)
PRIOFR EQU  >B428              frames the player's sounds keep the guards'
*                              footsteps quiet (the lock's clicks, shots)
TONEON EQU  >A228              set while a tone (SNDTON) sounds: footsteps
*                              wait (SPKSHT), so a tone such as the lock's
*                              click is never cut or covered by them
* SNDTON: a tone on channel 1; R13 = divider (111861 Hz / divider),
* R14 = frames. Keeps every other register.
SNDTON MOV  @SGQ,@SGQ          (silent: the wall's crash sound)
       JEQ  STN0
       RT
STN0   DECT R10
       MOV  R7,*R10
       MOV  R13,R7
       ANDI R7,>000F
       ORI  R7,>0080
       SWPB R7
       MOVB R7,@SOUND
       MOV  R13,R7
       SRL  R7,4
       SWPB R7
       MOVB R7,@SOUND
       LI   R7,>9200           channel 1 volume (loud)
       MOVB R7,@SOUND
       SETO @TONEON
       MOV  R14,@SNDTMR
       MOV  *R10+,R7
       RT
* SNDNOI: noise; R13 high = noise control (>E4-E6 white, high to low
* pitch), R14 = frames
SNDNOI MOV  @SGQ,@SGQ          (silent: the wall's crash sound)
       JEQ  SNN0
       RT
SNN0   DECT R10
       MOV  R7,*R10
       MOVB R13,@SOUND
       LI   R7,>F100           noise volume
       MOVB R7,@SOUND
       MOV  R14,@SNDTMR
       MOV  *R10+,R7
       RT
* SNDOFF: all channels silent
SNDOFF DECT R10
       MOV  R7,*R10
       LI   R7,>9F00
       MOVB R7,@SOUND
       LI   R7,>BF00
       MOVB R7,@SOUND
       LI   R7,>DF00
       MOVB R7,@SOUND
       LI   R7,>FF00
       MOVB R7,@SOUND
       CLR  @SNDTMR
       CLR  @TONEON
       MOV  *R10+,R7
       RT
* TTICK: wait for the next PC timer tick (18.2 Hz). The TMS9901 timer
* (46875 counts a second) keeps the time: each tick ends 2575 counts
* after the one before, however long the game took in between (more
* than two ticks behind: start counting again from now). The sound
* stops when its frames (60 Hz video frames) run out. Keeps R1-R12.
TPER   EQU  2575               46875 / 18.2
TCOUNT EQU  >A22E              PC timer ticks so far
QAMODE EQU  >B0FE              set by tools/qa.py: the PC's timing
TLAST  EQU  >B0FC              the timer at the last tick
GVIS   EQU  >B400              8 words: the guard in each slot is drawn on the PC
*                              (LOC452 sets, SUB135 erases, LOADRM clears):
*                              only those are shown (BLDSPR)
KSTGL  EQU  >B0BA              FRMUPD: 0 / -1 by turns (the keyboard scan)
SIG    EQU  >B0BC              38 bytes: what the sprites were built from (CHGCHK)
VSTAT  EQU  >B0E2              the VDP status when it last told of a 5th sprite on a line
SATSH  EQU  >B0E4              the sprite table shown: SATAB or SATB
MISSED EQU  >B0E6              video frames missed in the game's room (FRMUPD)
LATE   EQU  >B0E8              PC timer ticks the game fell behind (TTICK)
FRTIM  EQU  >B0EE              the timer at the last FRMUPD
PSCOPY EQU  >8360              the sprite list copier (runs in the scratchpad, PSCSRC)
LIVE   EQU  >B0EC              set while the game's room shows (TIUPD; CLS clears it):
*                              FRMUPD then rebuilds the sprites every frame
TTICK  DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R12,*R10
TTK1   BL   @TREAD
       MOV  @TLAST,R0
       S    R13,R0
       ANDI R0,>3FFF           R0 = counts since the last tick
       CI   R0,TPER
       JHE  TTK2
       MOVB @VDPST,R14         a video frame: keys, sprites, the sound
       JLT  TTK6
       MOV  R13,@VCLT          (none yet: when we looked)
       MOVB R14,R0             (reading the status clears it: keep a 5th
       ANDI R0,>4000           sprite report for PUTSPR)
       JEQ  TTK1
       MOVB R14,@VSTAT
       JMP  TTK1
TTK6   MOVB R14,R0
       ANDI R0,>4000
       JEQ  TTK7
       MOVB R14,@VSTAT
TTK7   BL   @VBTIME            in time to swap the sprite tables?
       BL   @FARCAL
       DATA FRMUPD,>6000
       MOV  @PRIOFR,R14        the footsteps' quiet time
       JEQ  TTK5
       DEC  @PRIOFR
TTK5   MOV  @SNDTMR,R14
       JEQ  TTK1
       DEC  R14
       MOV  R14,@SNDTMR
       JNE  TTK1
       BL   @SNDOFF
       JMP  TTK1
TTK2   CI   R0,6*TPER          (up to 5 ticks behind are made up: the
       JL   TTK3               waits that come next end at once; GALERT
*                              sets this after a voice, Nov 2026)
       INC  @LATE              (counted: the game fell behind the PC's timer)
       MOV  R13,@TLAST         far behind: from now on
       JMP  TTK4
TTK3   MOV  @TLAST,R0
       AI   R0,-TPER
       ANDI R0,>3FFF
       MOV  R0,@TLAST
TTK4   INC  @TCOUNT            ticks so far (the alarm's beat)
       MOV  *R10+,R12
       MOV  *R10+,R11
       RT
* TREAD: R13 = the TMS9901 timer (0-16383)
TREAD  CLR  R12
       SBO  0                  clock mode
       STCR R13,15
       SBZ  0
       SRL  R13,1
       ANDI R13,>3FFF
       RT
* TINIT: start the TMS9901 timer (from 16383, over and over)
* VBTIME: a video frame has begun (VDPST said so); R13 = the timer
* now. The sprite tables may be swapped only in the vertical blank:
* swapped later, the VDP shows the old table above the swap and the new
* one below, so a guard who moved shows twice, or cut in two (Greg's
* ghosts, Nov 2026). Seen within VBPROM of a look that saw no frame,
* the blank began just now: noted in VBT, swap. Otherwise (the game was
* busy) the frame's start is worked out from VBT (frames 782 timer
* counts apart): too late (VBLATE) sets SPRLAT, and FRMUPD leaves the
* swap for a later frame. Keeps all registers but R0.
VBPROM EQU  64                 1.4 ms
VBLATE EQU  110                2.3 ms (the blank lasts 4.3 ms; writing the
*                              table takes up to about 1.5 ms)
VBTIME DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R2,*R10
       CLR  @SPRLAT
       MOV  @VCLT,R0
       S    R13,R0             (the timer counts down)
       ANDI R0,>3FFF
       CI   R0,VBPROM
       JH   VBT1
       MOV  R13,@VBT           just begun
       JMP  VBTX
VBT1   MOV  @VBT,R2
       S    R13,R2
       ANDI R2,>3FFF           counts since a known frame start
       CLR  R1
       DIV  @H782,R1           R2 = how far into this frame
       CI   R2,VBLATE
       JL   VBTX
       SETO @SPRLAT
VBTX   MOV  *R10+,R2
       MOV  *R10+,R1
       RT
H782   DATA 782
TINIT  CLR  R12
       SBO  0
       LI   R13,>7FFF          clock mode, load 3FFFh
       LDCR R13,15
       SBZ  0
       DECT R10
       MOV  R11,*R10
       BL   @TREAD
       MOV  R13,@TLAST
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* VOICE: play voice R13 (0-6; gen/voices.asm) on the sound chip, if
* it is there: 4-bit samples sent as the volume of channel 1 (set to
* an ultrasonic tone), two per byte. The player runs in the
* scratchpad because the voice's bank replaces the program while it
* plays. The game waits until the voice ends (the PC waits for its
* Sound Blaster sample too). Keeps every register but R13, R14.
*---------------------------------------------------------------
PLYRAM EQU  >8320              the player, copied here (96 bytes free)
VOICE  CI   R13,7
       JHE  VOX0
       MOV  R13,R14
       SLA  R14,1
       A    R13,R14
       SLA  R14,1              R14 = voice * 6
       MOV  @VOXTAB+4(R14),R13
       JNE  VOX1
VOX0   RT
VOX1   AI   R10,-22
       MOV  R0,*R10
       MOV  R1,@2(R10)
       MOV  R2,@4(R10)
       MOV  R3,@6(R10)
       MOV  R4,@8(R10)
       MOV  R5,@10(R10)
       MOV  R6,@12(R10)
       MOV  R7,@14(R10)
       MOV  R8,@16(R10)
       MOV  R9,@18(R10)
       MOV  R11,@20(R10)
       LI   R1,PLYSRC          copy the player
       LI   R2,PLYRAM
       LI   R3,PLYEND-PLYSRC
VOXC   MOVB *R1+,*R2+
       DEC  R3
       JNE  VOXC
       MOV  R13,R2             bytes
       MOV  @VOXTAB(R14),R7    the voice's bank
       MOV  @VOXTAB+2(R14),R1  its address
       LI   R4,>9000           channel 1 volume command
       LI   R8,VOXDLY
       LI   R0,>8100           channel 1: divider 1 (ultrasonic)
       MOVB R0,@SOUND
       CLR  R0
       MOVB R0,@SOUND
       BL   @PLYRAM
       BL   @SNDOFF
       MOV  *R10+,R0
       MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       MOV  *R10+,R11
       RT
* the player (runs at PLYRAM): R1 = data, R2 = bytes, R4 = >9000,
* R7 = the voice's bank, R8 = delay per sample
PLYSRC CLR  *R7                the voice's bank
PLY    MOVB *R1+,R0            two samples
       MOV  R0,R5
       SRL  R0,4               the first: high nibble
       SOC  R4,R0
       MOVB R0,@SOUND
       MOV  R8,R6
PLD1   DEC  R6
       JNE  PLD1
       ANDI R5,>0F00           the second: low nibble
       SOC  R4,R5
       MOVB R5,@SOUND
       MOV  R8,R6
PLD2   DEC  R6
       JNE  PLD2
       DEC  R2
       JNE  PLY
       MOV  @CURBNK,R7         back to the program's bank
       CLR  *R7
       RT
PLYEND

* read-only tables from the original code segment (every bank reads them)
       COPY "gen/tables.asm"
       COPY "gen/voices.asm"

*****************************************************************
* bank 0: start-up, screen, bunker builder, random numbers
*****************************************************************
       BANK 0
MAIN   LIMI 0
       LWPI WS
       LI   R10,STACK
       LI   R0,>6000
       MOV  R0,@CURBNK
*      bank access routines into the scratchpad
       LI   R1,FARSRC
       LI   R2,FARRAM
       LI   R3,FAREND-FARRAM
FRLP   MOVB *R1+,*R2+
       DEC  R3
       JNE  FRLP
       LI   R1,PSCSRC          the sprite list copier into the scratchpad
       LI   R2,PSCOPY
       LI   R3,(PSCEND-PSCSRC)/2
PSCL   MOV  *R1+,*R2+
       DEC  R3
       JNE  PSCL
       CLR  @VSTAT
       BL   @TILESU            VDP registers, the tile patterns
       BL   @FARCAL            a disk controller? the saved game from
       DATA DLOAD,>600A        DSK1 (before the sprite patterns: the
*                              controller uses video memory >37D8->3FFF)
*      sprite patterns: 0-53 the characters' (SETVAR copies them),
*      then the gunshot flash
       BL   @SPRINI
*      the original variables, and the bunker the program starts with
       LI   R1,CSBK
       CLR  R4
       LI   R2,CS
       LI   R3,>2000
       BL   @FARCPY
*      variables above the first 8 KB: their own RAM area
       LI   R9,CLUSTB
CLB    MOV  *R9+,R2            TI address (0 = done)
       JEQ  CLBX
       MOV  *R9+,R4            code-segment offset
       MOV  *R9+,R3            length
       LI   R1,CSBK
       BL   @FARCPY
       JMP  CLB
CLBX   LI   R0,>0100           no Sound Blaster (as with -nosb)
       SOCB R0,@C_FLAGS
       LI   R1,DSBK
       LI   R4,>3000
       LI   R2,S9
       LI   R3,>4000
       BL   @FARCPY
       CLR  @KEYPRV
       CLR  @QAMODE            (tools/qa.py sets it)
       CLR  @LIVE
       CLR  @MISSED
       CLR  @TONEON
       CLR  @PRIOFR
       CLR  @DBGON
       CLR  @SGQ               (MAME starts with junk here: footsteps were
*                              silent until the first wall bump)
       CLR  @VBT
       CLR  @SPRLAT
       CLR  @LATE
       SETO @FRTIM
       BL   @TINIT             the timer for the game's speed
       BL   @SHOWGM
*      display on
       LI   R0,>81C2
       BL   @VWTR
*      the title screen (the room browser below is for the tests)
BOOTED BL   @FARCAL
       DATA TITLE,>600A

*---------------------------------------------------------------
* frame loop
*---------------------------------------------------------------
FRAME  MOVB @VDPST,R0
       JGT  FRAME              wait for the vertical blank (bit 7)
       JEQ  FRAME
       BL   @PUTSPR
       BL   @KEYS
       JMP  FRAME

*---------------------------------------------------------------
* PUTSPR: write the sprite attributes, starting at a rotating
* index so that sprites past 4 on a line take turns (flicker)
*---------------------------------------------------------------
PUTSPR DECT R10
       MOV  R11,*R10
       AI   R10,-14
       MOV  R4,*R10
       MOV  R5,@2(R10)
       MOV  R6,@4(R10)
       MOV  R7,@6(R10)
       MOV  R8,@8(R10)
       MOV  R9,@10(R10)
       MOV  R15,@12(R10)
       LI   R15,VDPWD          R15 = the VDP data port (for PSCOPY)
       LI   R0,SATAB+SATB      the table not shown
       S    @SATSH,R0
       BL   @VWADR
       MOV  @BADGT,R0         TI: a pass or the money by the player,
       JEQ  PS0               first, so it always shows
       MOVB @BADGY,*R15
       MOVB @BADGX,*R15
       MOVB @BADGP0,*R15
       LI   R0,>0F00           white
       MOVB R0,*R15
       MOVB @BADGY,*R15        a black block behind it, so the number
       MOVB @BADGX,*R15        reads over the player
       LI   R0,(SPRDYN+8)*4*256
       MOVB R0,*R15
       LI   R0,>0100           black
       MOVB R0,*R15
PS0    MOV  @CHN,R7            R7 = the characters
       JEQ  PSEND
       MOV  @ROT,R8            R8 = the one shown first
       C    R8,R7
       JL   PS1
       CLR  R8
PS1    MOVB @VSTAT,R0          the VDP dropped a sprite on a crowded
       JEQ  PS2                line last frame: the next character goes
       CLR  @VSTAT             first (whole characters take turns, so one
       MOV  R8,R0              that is dropped flickers as a whole, not in
       INC  R0                 pieces, and each gets its turn; with no
       C    R0,R7              crowded line the order stays, so nothing
       JL   PS1A               flickers)
       CLR  R0
PS1A   MOV  R0,@ROT
       MOV  R0,R8
PS2    MOV  R7,R9              all the characters, from R8 on
PS3    MOV  R8,R13
       SLA  R13,1
       MOV  @CHST(R13),R1
       MOV  @CHST+2(R13),R2
       BL   @PSW
       INC  R8
       C    R8,R7
       JL   PS4
       CLR  R8
PS4    DEC  R9
       JNE  PS3
PSEND  LI   R0,>D000           end of the sprite list
       MOVB R0,*R15
       LI   R0,SATAB+SATB      then show it: one register write, so the
       S    @SATSH,R0          VDP never reads a table half written
       MOV  R0,@SATSH
       SRL  R0,7
       AI   R0,>8500           register 5 = address / >80
       BL   @VWTR
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       MOV  *R10+,R15
       MOV  *R10+,R11
       RT
* PSW: sprites R1 to R2 - 1 into the table (their attributes in
* SABUF), by PSCOPY in the scratchpad
PSW    S    R1,R2
       JGT  PSW1
       RT
PSW1   SLA  R1,2
       AI   R1,SABUF
       B    @PSCOPY
* PSCSRC: copied to PSCOPY (the scratchpad's 16-bit memory, so its
* instruction fetches have no wait states): R2 sprites from R1 to
* the VDP data port in R15, 4 bytes a sprite, unrolled
PSCSRC MOVB *R1+,*R15
       MOVB *R1+,*R15
       MOVB *R1+,*R15
       MOVB *R1+,*R15
       DEC  R2
       JNE  PSCSRC             (relative: right in the copy too)
       RT
PSCEND
* CHGCHK: R0 <> 0 when what the sprites show changed since the last
* call (the player's room, cell, walk and gun directions, dagger;
* each slot's type, cell, direction and gun direction), kept in SIG.
* Unchanged (the usual case) costs two instructions a byte; at the
* first difference everything is copied.
CHGCHK LI   R1,SIG
       LI   R2,CHGTB
       LI   R3,5
CK1    MOV  *R2+,R4
       CB   *R4,*R1+
       JNE  CKCOPY
       DEC  R3
       JNE  CK1
       INC  R1                 (even)
       MOV  @CURBAS,R4
       AI   R4,>80
       LI   R3,8
CK3    CB   *R4+,*R1+          the slot's 4 bytes, unrolled
       JNE  CKCOPY
       CB   *R4+,*R1+
       JNE  CKCOPY
       CB   *R4+,*R1+
       JNE  CKCOPY
       CB   *R4+,*R1+
       JNE  CKCOPY
       AI   R4,12
       DEC  R3
       JNE  CK3
       CLR  R0                 unchanged
       RT
CKCOPY LI   R1,SIG             changed: keep it all
       LI   R2,CHGTB
       LI   R3,5
CK5    MOV  *R2+,R4
       MOVB *R4,*R1+
       DEC  R3
       JNE  CK5
       INC  R1
       MOV  @CURBAS,R4
       AI   R4,>80
       LI   R3,8
CK6    MOVB *R4+,*R1+
       MOVB *R4+,*R1+
       MOVB *R4+,*R1+
       MOVB *R4+,*R1+
       AI   R4,12
       DEC  R3
       JNE  CK6
       SETO R0
       RT
CHGTB  DATA C_ROOM_INDEX,C_V4E5,C_MOVE_DIR,C_GUN_DIR,C_V4D9

*---------------------------------------------------------------
* KEYS (room browser): N = next room, P = previous room,
* A = build a new bunker (menu option A). Acts on key press.
*---------------------------------------------------------------
KEYS   DECT R10
       MOV  R11,*R10
       CLR  R1                 R1 = key now (0 none, 1 N, 2 P, 3 A)
       LI   R12,>0024
       LI   R0,>0400           keyboard column 4
       LDCR R0,3
       LI   R12,>0006
       TB   0                  N
       JEQ  KYP
       LI   R1,1
       JMP  KYGOT
KYP    LI   R12,>0024
       LI   R0,>0500           keyboard column 5
       LDCR R0,3
       LI   R12,>0006
       TB   2                  P
       JEQ  KYA
       LI   R1,2
       JMP  KYGOT
KYA    TB   5                  A
       JEQ  KYGOT
       LI   R1,3
KYGOT  C    R1,@KEYPRV
       JEQ  KYX                same as last frame
       MOV  R1,@KEYPRV
       MOV  R1,R1
       JEQ  KYX
       CI   R1,3
       JNE  KYROOM
       LI   R0,>0D00           a game is starting (loc_8: startKey = CR)
       MOVB R0,@C_START_KEY
       BL   @LOC347
       BL   @SHOWGM
       JMP  KYX
KYROOM MOV  @ROOMNO,R0
       CI   R1,1
       JNE  KYPREV
       INC  R0
       JMP  KYNEW
KYPREV DEC  R0
KYNEW  ANDI R0,63
       MOV  R0,@ROOMNO
       BL   @NEWRM
KYX    MOV  *R10+,R11
       RT

* SHOWGM: show the game's current room (roomIndex)
SHOWGM DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB @C_ROOM_INDEX,R0
       SWPB R0
       ANDI R0,63
       MOV  R0,@ROOMNO
       BL   @NEWRM
       MOV  *R10+,R11
       RT

* TISHOW: the TI screen after the game redraws a room: the current
* room's walls and characters.  Keeps R1-R9.
TISHOW DECT R10
       MOV  R11,*R10
       AI   R10,-16
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       MOV  R4,@6(R10)
       MOV  R5,@8(R10)
       MOV  R6,@10(R10)
       MOV  R7,@12(R10)
       MOV  R8,@14(R10)
       DECT R10
       MOV  R9,*R10
       CLR  R0
       MOVB @C_ROOM_INDEX,R0
       SWPB R0
       ANDI R0,63
       MOV  R0,@ROOMNO
       LI   R0,C_V597          the live room (loadRoomData's copy)
       MOV  R0,@CURBAS
       BL   @DRAWRM
       BL   @TIUPD0
       MOV  *R10+,R9
       MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* TIUPD: the TI screen after each pass of the main loop: the
* sprites (the player, guards) and the objects (STUPD). Keeps
* R1-R9.
*---------------------------------------------------------------
TIUPD  DECT R10
       MOV  R11,*R10
       AI   R10,-18
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       MOV  R4,@6(R10)
       MOV  R5,@8(R10)
       MOV  R6,@10(R10)
       MOV  R7,@12(R10)
       MOV  R8,@14(R10)
       MOV  R9,@16(R10)
       LI   R0,C_V597
       MOV  R0,@CURBAS
       SETO @LIVE              (FRMUPD: see LIVE)
       BL   @TIUPD0
       MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       MOV  *R10+,R11
       RT
TIUPD0 DECT R10
       MOV  R11,*R10
       BL   @BLDSPR
       BL   @SLIDE
       BL   @FARCAL            the objects (bank 2)
       DATA STUPD,>6004
       BL   @PUTSPR
       MOV  *R10+,R11
       RT

VDPRD0 EQU  >8800              VDP read data
* VWADRD: set the VDP read address to R0
VWADRD SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       RT


* FLSHON: the gunshot bang for one tick, where the PC draws it
* (fire_gun, and the guards: glyph 71h by the gun, v8b6 and v8c2 by
* the gun direction): R0 = gun direction (high byte), the shooter's
* cell (low byte). It takes sprites 0 and 1 for that tick; FLSHOF
* puts the sprites back. Keep R1-R12.
FLSHON DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R6,*R10
       DECT R10
       MOV  R7,*R10
       MOV  R0,R7
       SRL  R7,8               R7 = the gun direction
       CI   R7,10
       JLE  FL1
       CLR  R7
FL1    MOVB @BANGX(R7),R6
       SRA  R6,8
       MOVB @BANGY(R7),R7
       SRL  R7,8
       ANDI R0,>00FF
       DECT R10
       MOV  R0,*R10
       ANDI R0,7
       SLA  R0,5
       A    R0,R6              x = column * 32 - 4 + offset
       JGT  FL2
       CLR  R6
FL2    MOV  *R10+,R0
       SRL  R0,3
       SLA  R0,4
       A    R0,R7
       AI   R7,7               y - 1 = row * 16 + 8 + offset - 1
       MOV  @SATSH,R0          the table shown
       BL   @VWADR
       SWPB R7
       SWPB R6
       MOVB R7,@VDPWD
       MOVB R6,@VDPWD
       LI   R0,SPRDYN*4*256
       MOVB R0,@VDPWD
       LI   R0,>0700           cyan
       MOVB R0,@VDPWD
       MOVB R7,@VDPWD
       MOVB R6,@VDPWD
       LI   R0,>DC00           pattern SPRDYN+1 (55 * 4)
       MOVB R0,@VDPWD
       LI   R0,>0D00           magenta
       MOVB R0,@VDPWD
       SETO @SAFLSH            (FRMUPD leaves the sprites alone)
       MOV  *R10+,R7
       MOV  *R10+,R6
       MOV  *R10+,R11
       RT
* where the bang goes by gun direction (pixels from the cell's corner)
BANGX  BYTE -4,20,20,-4,-4,-4,-4,-4,28,28,28
BANGY  BYTE 0,24,8,0,16,24,8,0,16,24,8
       EVEN
FLSHOF DECT R10
       MOV  R11,*R10
       CLR  @SAFLSH
       AI   R10,-6
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       BL   @PUTSPR
       MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R11
       RT
*---------------------------------------------------------------
* TIBADG: the pass (glyph 14h-18h) or money ('$', 24h) in R0's low
* byte, shown by the player's cell as the PC draws it (bribe_guard,
* loc_529: 16 pixels right of and 16 down from the cell's corner,
* with glyph 13h) for a second. Keeps every register but R0.
*---------------------------------------------------------------
BADGT  EQU  >A1F4              frames left to show it
BADGY  EQU  >A1F6              its sprite: y - 1, x, pattern
BADGX  EQU  >A1F7
BADGP0 EQU  >A1F8
TIBADG DECT R10
       MOV  R1,*R10
       ANDI R0,>00FF
       AI   R0,-20             passes 1-5: 0-4
       CI   R0,4
       JLE  TB1
       LI   R0,5               the money
TB1    AI   R0,SPRDYN+2
       SLA  R0,2
       SWPB R0
       MOVB R0,@BADGP0
       CLR  R0
       MOVB @C_V4E5,R0
       SWPB R0
       MOV  R0,R1
       ANDI R1,7
       SLA  R1,5
       AI   R1,12              x = column * 32 + 12
       SWPB R1
       MOVB R1,@BADGX
       SRL  R0,3
       SLA  R0,4
       AI   R0,23              y - 1 = row * 16 + 24 - 1
       SWPB R0
       MOVB R0,@BADGY
       LI   R0,60
       MOV  R0,@BADGT
       MOV  @SAFLSH,R0         shown at once (the guard's answer, a voice,
       JNE  TB2                may keep the CPU busy for a while)
       DECT R10
       MOV  R11,*R10
       AI   R10,-6
       MOV  R2,*R10
       MOV  R3,@2(R10)
       MOV  R13,@4(R10)
       BL   @PUTSPR
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R13
       MOV  *R10+,R11
TB2    MOV  *R10+,R1
       RT

*---------------------------------------------------------------
* TILESU: the VDP registers (Graphics II, display off) and the tile
* patterns and colors: walls, font, pass icons (MAIN, and PICOFF after
* a picture)
*---------------------------------------------------------------
TILESU DECT R10
       MOV  R11,*R10
*      VDP registers: Graphics II, display off while loading
       LI   R1,VREGS
       LI   R2,>8000
VRLP   MOVB *R1+,R0
       SRL  R0,8
       SOC  R2,R0
       BL   @VWTR
       AI   R2,>0100
       CI   R2,>8800
       JLT  VRLP
       LI   R0,SATAB           (register 5: table A)
       MOV  R0,@SATSH
*      wall patterns and colors (one set: the three thirds share it)
       CLR  R3
THLP   MOV  R3,R0
       BL   @VWADR
       LI   R1,WALLPT
       LI   R2,64*8
       BL   @VCOPY
       MOV  R3,R0
       AI   R0,>2000
       BL   @VWADR
       LI   R2,64*8
       LI   R4,WALLCL*256
CLLP   MOVB R4,@VDPWD
       DEC  R2
       JNE  CLLP
*      the font: patterns 64-159, white on black
       CLR  R3
FNLP   MOV  R3,R0
       AI   R0,64*8
       BL   @VWADR
       LI   R1,FONTPT
       LI   R2,96*8
       BL   @VCOPY
       MOV  R3,R0
       AI   R0,>2200           color table + 64*8 (xas99 works left to right)
       BL   @VWADR
       LI   R2,96*8
       LI   R4,>F100
FNCL   MOVB R4,@VDPWD
       DEC  R2
       JNE  FNCL
*      the pass icons: patterns 238-242, the digits 1-5 black on a
*      white box (placeholders until Greg draws them)
       LI   R0,PASPAT*8
       BL   @VWADR
       LI   R1,>11*8+FONTPT
       LI   R2,5*8
BPI1   MOVB *R1+,R0
       INV  R0
       MOVB R0,@VDPWD
       DEC  R2
       JNE  BPI1
       LI   R0,PASPAT*8+>2000
       BL   @VWADR
       LI   R2,5*8
       LI   R0,>F100
BPI2   MOVB R0,@VDPWD
       DEC  R2
       JNE  BPI2
       BL   @FARCAL            TI: the patterns into the 2nd and 3rd
       DATA PAT3A,>6006        thirds too (redraw.asm; Dec 2026)
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* Pictures: the PC's title and end pictures (gen/pictures.asm, banks
* PICBK on) in the TI's bitmap mode. Bitmap mode needs the video
* memory where a saved game is kept, so with a game saved they are
* not shown (Greg, Nov 2026).
* PICON: show picture R0 (0 title, 1 end): R0 = 1 if shown, 0 if not.
* PICWT: wait up to R3 ticks for Return (another key starts the wait
* again): R8 = >0D00 if pressed.
* PICOFF: back to the tile screen (CLS follows).
*---------------------------------------------------------------
PICON  DECT R10
       MOV  R11,*R10
       MOV  R0,R9              the picture's first bank select address
       SLA  R9,2
       AI   R9,PICBK
       MOV  @SVMAG,R0          a game saved (save.asm's mark): no
       CI   R0,>B5C2           picture, unless it is on DSK1 too: then
       JNE  PCN1               the picture, and the menu reads the save
       MOV  @SVDISK,R0         from the disk again (start.asm)
       CI   R0,>B5C2           (>B5C2: a mark, not left-over memory)
       JNE  PCNN
       CLR  @SVMAG
       JMP  PCN1
PCNN   CLR  R0
       JMP  PCNX
PCN1
       LI   R0,>8182           display off
       BL   @VWTR
       LI   R0,>83FF           colors >2000, all three thirds
       BL   @VWTR
       LI   R0,>8403           patterns >0000, all three thirds
       BL   @VWTR
       LI   R0,NTAB            names: 0-255, three times
       BL   @VWADR
       LI   R1,768
       CLR  R0
PCN2   MOVB R0,@VDPWD
       AI   R0,>100
       DEC  R1
       JNE  PCN2
       CLR  @NSPRT             no sprites (PUTSPR runs every frame)
       CLR  @CHN
       CLR  @BADGT
       CLR  @LIVE
       MOV  @SATSH,R0          the table shown
       BL   @VWADR
       LI   R0,>D000
       MOVB R0,@VDPWD
       LI   R0,PCOPY           the copier into the scratchpad
       LI   R1,PLYRAM
       LI   R2,(PCEND-PCOPY)/2
PCN3   MOV  *R0+,*R1+
       DEC  R2
       JNE  PCN3
       CLR  R0                 patterns
       BL   @VWADR
       MOV  R9,R12
       BL   @PLYRAM
       LI   R0,>2000           colors
       BL   @VWADR
       MOV  R9,R12
       INCT R12
       BL   @PLYRAM
       LI   R0,>81C2           display on
       BL   @VWTR
       LI   R0,1
PCNX   MOV  *R10+,R11
       RT
* PCOPY: copied to the scratchpad and run there: 6 KB from bank R12
* (address >6000) to the VDP
PCOPY  CLR  *R12
       LI   R5,>6000
       LI   R6,6144
PC1    MOVB *R5+,@VDPWD
       DEC  R6
       JNE  PC1
       MOV  @CURBNK,R6
       CLR  *R6
       RT
PCEND
* SPRINI: the fixed sprite patterns (the gunshot flash, the passes, the
* money), and no character pictures loaded: at start-up, and after a
* disk use (its controller keeps >37D8->3FFF, disk.asm DEND)
SPRINI LI   R0,SPRDYN*32+SPTAB
       MOV  R11,R7
       BL   @VWADR
       LI   R1,FLASHP          the gunshot bang (patterns SPRDYN, +1),
       LI   R2,64              then the passes and money (+2 to +7)
       BL   @VCOPY
       LI   R1,BADGP
       LI   R2,7*32
       BL   @VCOPY
       LI   R0,GRPVAR          no character pictures loaded yet
       LI   R1,9
BTG1   SETO *R0+
       DEC  R1
       JNE  BTG1
       B    *R7
PICWT  DECT R10
       MOV  R11,*R10
       MOV  R3,@PWINI          R3 = ticks to wait
       CLR  R8
PW1    DECT R10
       MOV  R3,*R10
       LI   R0,>0100
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  PW2
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CB   @WS+3,@HXCR
       JNE  PW3
       MOV  *R10+,R3
       LI   R8,>0D00
       JMP  PWX
PW3    MOV  @PWINI,*R10        another key: the wait starts again
PW2    BL   @TTICK
       MOV  *R10+,R3
       DEC  R3
       JNE  PW1
PWX    MOV  *R10+,R11
       RT
HXCR   BYTE >0D
       EVEN
PICOFF DECT R10
       MOV  R11,*R10
       BL   @TILESU
       LI   R0,>81C2           display on
       BL   @VWTR
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* FRMUPD: every video frame while the game waits for the PC timer
* (TTICK): the keyboard is scanned (no key press is missed between
* the game's reads), and the sprites are redrawn (their order turns,
* see PUTSPR). Keeps R1-R12.
*---------------------------------------------------------------
SACUR  EQU  >B220              32 x (y, x): where each sprite is shown
SAFLSH EQU  >A226              set while the gunshot flash shows
FRMUPD DECT R10
       MOV  R11,*R10
       AI   R10,-20
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       MOV  R4,@6(R10)
       MOV  R5,@8(R10)
       MOV  R6,@10(R10)
       MOV  R7,@12(R10)
       MOV  R8,@14(R10)
       MOV  R9,@16(R10)
       MOV  R12,@18(R10)
       MOV  @LIVE,R0           in the game's room: video frames missed
       JEQ  FRM2               since the last call (the timer counts down
       DECT R10                46875 a second, 781 a frame); counted in
       MOV  R13,*R10           MISSED (QA, and the Classic99 debugger)
       BL   @TREAD
       MOV  @FRTIM,R0
       MOV  R13,@FRTIM
       INC  R0                 (the first call in the room: none)
       JEQ  FRM1
       DEC  R0
       S    R13,R0
       ANDI R0,>3FFF
       CI   R0,781+390
       JL   FRM1
       AI   R0,390             frames that went by, less this one
       CLR  R12
       MOV  R0,R13
       DIV  @H781,R12          R12 = (elapsed + 390) / 781
       DEC  R12
       A    R12,@MISSED
FRM1   MOV  *R10+,R13
       JMP  FRM3
FRM2   SETO @FRTIM             (not in the room: start again)
FRM3   MOV  @SAFLSH,R0         first the sprite list, built last frame, so
       JNE  FRK                it is written while the VDP is in its
       MOV  @SPRLAT,R0         vertical blank (4.3 ms, 2 us a byte); not
       JNE  FRK                when seen too late (VBTIME)
       BL   @PUTSPR
FRK    INV  @KSTGL             the keyboard every other frame (33 ms:
       JEQ  FRK2               a key press lasts longer), half the cost
       BL   @FARCAL
       DATA KSCAN,>6004
FRK2
       MOV  @BADGT,R0          the pass shown by the player: its time
       JEQ  FRB
       DEC  @BADGT
FRB
       MOV  @SAFLSH,R0
       JNE  FRX
       MOV  @LIVE,R0           then the list for the next frame: in the
       JEQ  FRS                game's room from the live state, so a guard
       CLR  R0                 shows where it is as soon as it moves, as
       MOVB @C_ROOM_INDEX,R0   the PC draws it then (not after the whole
       SWPB R0                 pass)
       C    R0,@ROOMNO         (not while the next room is being drawn)
       JNE  FRS
       BL   @CHGCHK            rebuilt only when something they show
       MOV  R0,R0              changed
       JEQ  FRX
       DECT R10
       MOV  R13,*R10
       DECT R10
       MOV  R15,*R10
       BL   @BLDSPR
       MOV  *R10+,R15
       MOV  *R10+,R13
FRS    BL   @SLIDE
FRX    MOV  @DBGON,R0          (FCTN+D: the debugger's view, help.asm)
       JEQ  FRX1
       BL   @FARCAL
       DATA DBGMIR,>6008
FRX1   MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       MOV  *R10+,R12
       MOV  *R10+,R11
       RT
* SLIDE: the sprites are shown at their cells (they jump a cell a
* step, as on the PC; Greg, Nov 2026)
SLIDE  MOV  @NSPRT,R2
       JEQ  SLX
       LI   R3,SABUF
       LI   R4,SACUR
SL1    MOVB *R3,*R4+
       MOVB @1(R3),*R4+
       AI   R3,4
       DEC  R2
       JNE  SL1
SLX    RT

*---------------------------------------------------------------
* NEWRM: show room @ROOMNO (walls and characters)
*---------------------------------------------------------------
NEWRM  DECT R10
       MOV  R11,*R10
       MOV  @ROOMNO,R0
       SWPB R0                 room x 256
       AI   R0,S9
       MOV  R0,@CURBAS
       BL   @DRAWRM
       BL   @BLDSPR
       BL   @SLIDE
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* DRAWRM: build the name table from the room's 72 cell flags.
* PREP first turns the cells into two tables of wall flags; the
* tiles then come from table lookups:
*   tile = t*16 + Hi + 2*Hs + 4*Vf + 8*V3   (t = column mod 4)
*---------------------------------------------------------------
DRAWRM DECT R10
       MOV  R11,*R10
       BL   @SNDOFF            (a footstep's noise must not run on while
*                              the room is drawn)
       SETO @STRCLR            a new name table: no stamps to take off,
       LI   R0,STCUR           none shown (all 11 entries)
       LI   R1,22
DRW0   SETO *R0+
       DEC  R1
       JNE  DRW0
       BL   @PREP
       LI   R0,NTAB
       BL   @VWADR
       LI   R2,32              tile row 0: above the room
       BL   @ZEROS
       CLR  R1                 R1 = cell row 0-9
DRROW  CLR  R2                 R2 = cell column 0-7
DRB    BL   @PTRS
*      boundary row: t = 0
       CLR  R6
       MOVB *R4,R6
       SWPB R6                 R6 = h
       CLR  R7
       MOVB @-1(R4),R7
       SWPB R7                 R7 = h of the cell on the left
       SOC  R6,R7
       SLA  R7,1
       A    R6,R7
       CLR  R8
       MOVB *R5,R8
       SWPB R8
       SLA  R8,2
       A    R8,R7
       CLR  R8
       MOVB @-9(R5),R8
       SWPB R8
       SLA  R8,3
       A    R8,R7
       SWPB R7
       MOVB R7,@VDPWD
*      t = 1 and 2
       MOV  R6,R7
       SLA  R7,1
       A    R6,R7
       AI   R7,16
       SWPB R7
       MOVB R7,@VDPWD
       SWPB R7
       AI   R7,16
       SWPB R7
       MOVB R7,@VDPWD
*      t = 3
       CLR  R7
       MOVB @1(R4),R7
       SWPB R7                 R7 = h of the cell on the right
       SOC  R6,R7
       SLA  R7,1
       A    R6,R7
       CLR  R8
       MOVB @1(R5),R8
       SWPB R8
       SLA  R8,2
       A    R8,R7
       CLR  R8
       MOVB @-8(R5),R8
       SWPB R8
       SLA  R8,3
       A    R8,R7
       AI   R7,48
       SWPB R7
       MOVB R7,@VDPWD
       INC  R2
       CI   R2,8
       JLT  DRB
       CI   R1,9               no interior row below the last boundary
       JEQ  DRDONE
*      interior row
       CLR  R2
DRI    BL   @PTRS
       CLR  R7
       MOVB *R5,R7
       SWPB R7
       SLA  R7,2
       SWPB R7
       MOVB R7,@VDPWD
       LI   R7,16*256
       MOVB R7,@VDPWD
       LI   R7,32*256
       MOVB R7,@VDPWD
       CLR  R7
       MOVB @1(R5),R7
       SWPB R7
       SLA  R7,2
       AI   R7,48
       SWPB R7
       MOVB R7,@VDPWD
       INC  R2
       CI   R2,8
       JLT  DRI
       INC  R1
       JMP  DRROW
DRDONE LI   R2,4*32            tile rows 20-23: below the room
       BL   @ZEROS
       BL   @TIPASS
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* TIPASS: the passes the player has, on the tile row above the room
* (the PC's column left of the room, print_passes): a box with the
* pass number in columns 0, 2, 4, 6, 8, blank for a pass not had.
* Keeps every register but R13, R14.
*---------------------------------------------------------------
PASPAT EQU  238                the pass icons' patterns
TIPASS DECT R10
       MOV  R0,*R10
       DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R2,*R10
       DECT R10
       MOV  R11,*R10
       LI   R0,NTAB
       BL   @VWADR
       CLR  R1
       MOVB @C_PASSES,R1
       SRL  R1,8
       LI   R2,PASPAT*256
TP1    CLR  R0
       SRL  R1,1
       JNC  TP2
       MOV  R2,R0
TP2    MOVB R0,@VDPWD
       CLR  R0
       MOVB R0,@VDPWD
       AI   R2,>100
       CI   R2,(PASPAT+5)*256
       JNE  TP1
       MOV  *R10+,R11
       MOV  *R10+,R2
       MOV  *R10+,R1
       MOV  *R10+,R0
       RT

* PTRS: R4 = HWT + r*10 + k + 1, R5 = VWT + (r+1)*9 + k
PTRS   MOV  R1,R4
       SLA  R4,1
       MOV  R4,R5
       SLA  R4,2
       A    R5,R4              r*10
       A    R2,R4
       AI   R4,HWT+1
       MOV  R1,R5
       INC  R5
       MOV  R5,R0
       SLA  R5,3
       A    R0,R5              (r+1)*9
       A    R2,R5
       AI   R5,VWT
       RT

* ZEROS: write R2 zero bytes to the VDP
ZEROS  CLR  R0
ZLP    MOVB R0,@VDPWD
       DEC  R2
       JNE  ZLP
       RT

* PREP: fill HWT (rows 0-9, columns -1..8) and VWT (rows -1..9,
* boundaries 0-8) with 0 or 1
PREP   DECT R10
       MOV  R11,*R10
       LI   R3,HWT
       CLR  R6
PRH1   SETO R7
PRH2   BL   @HW
       SWPB R14
       MOVB R14,*R3+
       INC  R7
       CI   R7,8
       JLE  PRH2
       INC  R6
       CI   R6,9
       JLE  PRH1
       LI   R3,VWT
       SETO R6
PRV1   CLR  R7
PRV2   BL   @VW
       SWPB R14
       MOVB R14,*R3+
       INC  R7
       CI   R7,8
       JLE  PRV2
       INC  R6
       CI   R6,9
       JLE  PRV1
       MOV  *R10+,R11
       RT

* HW: R14 = 1 if a horizontal wall lies above cell (R6, R7)
HW     DECT R10
       MOV  R11,*R10
       CLR  R14
       BL   @CELL
       ANDI R9,>0400
       JNE  HWY
       DEC  R6
       BL   @CELL
       INC  R6
       ANDI R9,>0800
       JEQ  HWX
HWY    LI   R14,1
HWX    MOV  *R10+,R11
       RT

* VW: R14 = 1 if a vertical wall lies on boundary R7 in cell row R6
VW     DECT R10
       MOV  R11,*R10
       CLR  R14
       BL   @CELL
       ANDI R9,>0100
       JNE  VWY
       DEC  R7
       BL   @CELL
       INC  R7
       ANDI R9,>0200
       JEQ  VWX
VWY    LI   R14,1
VWX    MOV  *R10+,R11
       RT

* CELL: R9 high byte = flags of cell (R6 row, R7 column), 0 outside
CELL   CLR  R9
       CI   R6,0
       JLT  CELLX
       CI   R6,8
       JGT  CELLX
       CI   R7,0
       JLT  CELLX
       CI   R7,7
       JGT  CELLX
       MOV  R6,R8
       SLA  R8,3
       A    R7,R8
       A    @CURBAS,R8
       MOVB *R8,R9
CELLX  RT

*---------------------------------------------------------------
* BLDSPR: sprite attributes for the room shown: the player (in the
* game's current room) and every guard (object type 1xh)
*---------------------------------------------------------------
BLDSPR DECT R10
       MOV  R11,*R10
       LI   R3,SABUF
       CLR  R4                 sprite count
       CLR  @CHN               no characters yet
       CLR  R0
       MOVB @C_ROOM_INDEX,R0
       SWPB R0
       C    R0,@ROOMNO
       JNE  BSGRD
       CLR  R1                 the player: legs as he walks, the gun as
       MOVB @C_MOVE_DIR,R1     it points (PLYV)
       SWPB R1
       CI   R1,10
       JLE  BSP1
       CLR  R1
BSP1   MPY  @H11,R1            R2 = direction * 11
       CLR  R1
       MOVB @C_GUN_DIR,R1
       SWPB R1
       CI   R1,10
       JLE  BSP2
       CLR  R1
BSP2   A    R2,R1
       MOVB @C_V4D9,R0         the dagger in hand: its arm (loc_110)
       JEQ  BSP3
       AI   R1,121
BSP3   MOVB @PLYV(R1),R1
       SRL  R1,8
       CLR  R2                 group 0
       BL   @SETVAR
       BL   @CHMARK            the player: the first character
       CLR  R0
       MOVB @C_V4E5,R0         the player's cell
       SWPB R0
       BL   @ADDCH
BSGRD  MOV  @CURBAS,R5
       AI   R5,>80             object slots: 8 x 16 bytes
       LI   R15,8
BSLP   CLR  R0
       MOVB *R5,R0
       ANDI R0,>F000
       CI   R0,>1000           (officers: drawn with their desks)
       JNE  BSNX
       MOV  @CURBAS,R1         the game's room: only a guard the PC has
       CI   R1,C_V597          drawn and not erased (GVIS: one that left
       JNE  BSGD               the room, or is between turns, stays hidden)
       LI   R1,8
       S    R15,R1
       SLA  R1,1
       MOV  @GVIS(R1),R1
       JEQ  BSNX
BSGD   CLR  R1                 a guard: its direction * 11 + its gun
       MOVB @2(R5),R1          direction (loc_452)
       SWPB R1
       CI   R1,10
       JLE  BSG1
       CLR  R1
BSG1   MOV  R1,R6
       MPY  @H11,R1            R2 = direction * 11
       CLR  R1
       MOVB @3(R5),R1
       SWPB R1
       CB   @C_ROOM_INDEX,@HX3C  room 3Ch: the gun glyphs follow the
       JNE  BSG2                direction, the Fuehrer's are 0
       MOV  R6,R1
       MOV  @CURBAS,R0
       AI   R0,>80
       C    R5,R0
       JNE  BSG2
       LI   R1,FUEHV
       JMP  BSG3
BSG2   CI   R1,10
       JLE  BSG2A
       CLR  R1
BSG2A  A    R2,R1
       MOVB @GRDV(R1),R1
       SRL  R1,8
BSG3   LI   R2,9               group: 1-8, the slot
       S    R15,R2
       BL   @SETVAR
       JMP  BSADD
BSADD  BL   @CHMARK
       MOVB @1(R5),R0
       SRL  R0,8
       BL   @ADDCH
BSNX   AI   R5,16
       DEC  R15
       JNE  BSLP
       MOV  R4,@NSPRT
       MOV  @CHN,R13           the end of the last character
       SLA  R13,1
       MOV  R4,@CHST(R13)
       MOV  *R10+,R11          (ROT goes on: PUTSPR keeps it in range)
       RT
* CHMARK: a character starts at sprite R4
CHMARK MOV  @CHN,R13
       SLA  R13,1
       MOV  R4,@CHST(R13)
       INC  @CHN
       RT
CHN    EQU  >B0A2              characters in the sprite list
CHST   EQU  >B0A6              10 words: the sprite each one starts at
H11    DATA 11
H781   DATA 781
HX3C   BYTE >3C
       EVEN
SPRDYN EQU  54                 the gunshot flash's sprite pattern

*---------------------------------------------------------------
* SETVAR: show character picture R1 (a variant, see convert.py) with
* sprite group R2 (0 the player, 1-8 the room's slots), whose 5
* sprite patterns are 6*R2 to 6*R2+5. When the group showed another
* picture, the picture's patterns and layers are copied from its
* sprite bank (by LDSRC, run in the scratchpad). R1 = the group's
* layer table for ADDCH. Keeps R3-R5, R15.
*---------------------------------------------------------------
GRPVAR EQU  >B260              9 words: the picture each group shows
GRPLAY EQU  >B272              9 x 26 bytes: the layers (ADDCH format)
TMPH   EQU  >B3E0              20 bytes: a picture's header
SETVAR DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R12,*R10
       MOV  R2,R6
       SLA  R6,1
       C    R1,@GRPVAR(R6)
       JEQ  SVX
       MOV  R1,@GRPVAR(R6)
       CLR  R8                 R8 = its bank, R9 = its place there
       MOV  R1,R9
       DIV  @HPER,R8
       MOV  R9,R6
       MPY  @H212,R6           R7 = R9 * 212
       AI   R7,>6000
       SLA  R8,1
       AI   R8,SPRBK0
       MOV  R8,R12             R12 = its bank's select address
       MOV  R2,R0              the group's patterns
       MPY  @H192,R0           R1 = group * 192
       MOV  R1,R0
       AI   R0,SPTAB
       BL   @VWADR
       LI   R0,LDSRC           the loader into the scratchpad
       LI   R1,PLYRAM
       LI   R6,(LDEND-LDSRC)/2
SV1    MOV  *R0+,*R1+
       DEC  R6
       JNE  SV1
       BL   @PLYRAM
       MOV  R2,R0              the layers, as ADDCH reads them
       MPY  @H26,R0            R1 = group * 26
       AI   R1,GRPLAY
       MOV  R1,R6
       CLR  R0
       MOVB @TMPH,R0
       SWPB R0
       MOV  R0,*R6+            count
       MOV  R2,R7
       MPY  @H24,R7            R8 = group * 6 * 4: the first pattern
       LI   R9,TMPH+1
SV2    MOVB *R9+,*R6+          dx
       MOVB *R9+,*R6+          dy
       SWPB R8
       MOVB R8,*R6+            pattern
       SWPB R8
       AI   R8,4
       MOVB *R9+,*R6+          color
       DEC  R0
       JNE  SV2
SVX    MOV  R2,R0
       MPY  @H26,R0
       AI   R1,GRPLAY
       MOV  *R10+,R12
       MOV  *R10+,R11
       RT
HPER   DATA SPRPER
H212   DATA 212
H192   DATA 192
H26    DATA 26
H24    DATA 24
* LDSRC: copied to the scratchpad and run there, since the sprite bank
* replaces the program while it reads: R12 = the bank, R7 = the
* picture; its header to TMPH, its 6 patterns to the VDP
LDSRC  CLR  *R12
       LI   R6,20
       LI   R8,TMPH
LD1    MOVB *R7+,*R8+
       DEC  R6
       JNE  LD1
       LI   R6,192
LD2    MOVB *R7+,@VDPWD
       DEC  R6
       JNE  LD2
       MOV  @CURBNK,R6
       CLR  *R6
       RT
LDEND

* ADDCH: add the layers at R1 for a character in cell R0
* R3 = attribute pointer, R4 = count (both updated)
ADDCH  MOV  R0,R6
       ANDI R6,7
       SLA  R6,5
       AI   R6,4               R6 = x = column*32 + 4
       MOV  R0,R7
       SRL  R7,3
       SLA  R7,4
       AI   R7,15              R7 = y - 1 = row*16 + 16 - 1
       MOV  *R1+,R8            layers
ACLP   CI   R4,32
       JHE  ACX
       MOVB *R1+,R9
       SRA  R9,8               dx
       MOVB *R1+,R0
       SRA  R0,8               dy (above the cell when negative)
       A    R7,R0
       SWPB R0
       MOVB R0,*R3+            y
       A    R6,R9
       SWPB R9
       MOVB R9,*R3+            x
       MOVB *R1+,*R3+          pattern
       MOVB *R1+,*R3+          color
       INC  R4
       DEC  R8
       JNE  ACLP
ACX    RT

*****************************************************************
* random numbers
*****************************************************************
* GETRND (getRand): R0 = random byte 0-255, also in AL; the zero
* and sign flags (FZF, FSF) follow it. Keeps BX and R3-R12.
* While a game is being set up (startKey <> 0) the bytes come from
* the data segment at rndPtr (AH unchanged); otherwise AX gets the
* word at the seed in the 64 KB table, and the seed moves on by 1567
* (never to FFFFh).
GETRND DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R1,*R10            AX
       DECT R10
       MOV  R2,*R10            BX
       MOVB @C_START_KEY,R0
       JEQ  GRTAB
       MOVB @C_RND_PTR+1,R2    R2 = rndPtr (little-endian word)
       MOVB @C_RND_PTR,@R2LB
       MOV  R2,R1
       INC  R1
       MOVB R1,@C_RND_PTR+1
       MOVB @R1LB,@C_RND_PTR
       CI   R2,>3000
       JHE  GRRAM
       LI   R1,DSBK            data segment 0000-2FFF: in ROM
       BL   @FARB
       JMP  GRCAN
GRRAM  CI   R2,>7000
       JHE  GRNONE
       MOVB @>9000(R2),R0      900h segment: S9 + (R2 - >3000)
       JMP  GRCAN
GRNONE CLR  R0
GRCAN  MOV  @2(R10),R1         AX as it was, then AL = the byte
       MOVB R0,@WS+3
       JMP  GRX
GRTAB  MOVB @C_SEED+1,R2       R2 = seed
       MOVB @C_SEED,@R2LB
       MOV  R2,R13
       LI   R1,RNDBK
       BL   @FARB
       MOVB R0,R14             low byte
       MOV  R13,R2
       INC  R2
       LI   R1,RNDBK
       BL   @FARB
       MOVB R0,R1              AX = the word
       MOVB R14,@WS+3
       MOVB R14,R0
       MOVB @C_SEED+1,R13
       MOVB @C_SEED,@WS+27
GRSEED AI   R13,1567
       CI   R13,>FFFF
       JEQ  GRSEED
       MOVB R13,@C_SEED+1
       MOVB @WS+27,@C_SEED
GRX    MOV  *R10+,R2           BX
       INCT R10
       CLR  R13
       MOVB R0,R0
       JNE  GRZ
       LI   R13,>0100
GRZ    MOVB R13,@FZF
       CLR  R13
       MOVB R0,R0
       JGT  GRS
       JEQ  GRS
       LI   R13,>0100
GRS    MOVB R13,@FSF
       SRL  R0,8
       MOV  *R10+,R11
       RT

* RBITS (getRandBits): R0 = a random 1, 2, 4, 8 or 16
RBITS  DECT R10
       MOV  R11,*R10
RBLP   BL   @GETRND
       ANDI R0,>1F
       JEQ  RBLP
       MOV  R0,R1
       DEC  R1
       CZC  R1,R0              a power of two?
       JNE  RBLP
       MOV  *R10+,R11
       RT

*****************************************************************
* LOC347: build a new random bunker from optiona.dat
* (menu option A; menu.rs loc_347)
*****************************************************************
LOC347 DECT R10
       MOV  R11,*R10
*      loadOptionA: the 16 KB file into the 900h segment at offset 4
*      (its last 4 bytes fall outside the 16 KB segment and are unused)
       LI   R1,OPTABK
       CLR  R4
       LI   R2,S9+4
       LI   R3,>3FFC
       BL   @FARCPY
*      stamp every room with its number
       LI   R5,>0150
B1     MOVB R5,@S9(R5)         high byte of R5 = room number
       AI   R5,>0100
       CI   R5,>4000
       JL   B1
*      fewer objects on lower skill levels
       CLR  R3
       MOVB @C_SKILL_LEVEL,R3
       SWPB R3
       CI   R3,4
       JHE  B3
       CLR  R6
       MOVB @T_SKILL+>0F(R3),R6
       SWPB R6                 R6 = bx
       LI   R5,>0100
       CLR  R7
B2A    AI   R5,>80
       A    R6,R5
B2B    MOVB R7,@S9(R5)
       AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B2B
       CI   R5,>3B00
       JL   B2A
B3     BL   @SUB92
*      guards: random state
       LI   R5,>0180
B4     CLR  R0
       MOVB @S9(R5),R0
       ANDI R0,>F000
       CI   R0,>1000
       JNE  B4N
       BL   @GETRND
       ANDI R0,>0F
       CI   R0,>0B
       JL   B4A
       AI   R0,-6
B4A    SWPB R0
       MOVB R0,@S9+7(R5)
B4B    BL   @GETRND
       CI   R0,>15
       JHE  B4B
       SWPB R0
       MOVB R0,@S9+8(R5)
       CLR  R0
       MOVB R0,@S9+3(R5)
       MOVB R0,@S9+6(R5)
       MOVB R0,@S9+12(R5)
       BL   @GETRND
       ANDI R0,>1F
       SWPB R0
       MOVB R0,@S9+9(R5)
B4N    AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B4
       AI   R5,>80
       CI   R5,>4000
       JL   B4
*      closets: contents
       CLR  R3
       MOVB @C_SKILL_LEVEL,R3
       SWPB R3
       CLR  R6
       MOVB @T_SKILL+>13(R3),R6
       SWPB R6                 R6 = cl
       CLR  R7
       MOVB @T_SKILL+>18(R3),R7
       SWPB R7                 R7 = ch
       MOV  R6,R8              R8 = dh
       CLR  R9                 R9 = dl
       LI   R5,>0180
B5     CLR  R0
       MOVB @S9(R5),R0
       ANDI R0,>F000
       CI   R0,>2000
       JNE  B5N
       MOV  R9,R0
       ANDI R0,>0F
       CI   R0,>0A
       JNE  B5B
       LI   R0,5
       JMP  B5SET
B5B    CI   R0,>0B
       JNE  B5C
       MOV  R8,R8
       JEQ  B5B1
       DEC  R8
       JMP  B5SET
B5B1   LI   R0,1
       JMP  B5SET
B5C    CI   R0,>0C
       JNE  B5D
       MOV  R7,R7
       JEQ  B5C1
       DEC  R7
       JMP  B5SET
B5C1   LI   R0,4
       JMP  B5SET
B5D    CI   R0,>0D
       JNE  B5F
       MOV  R6,R6
       JEQ  B5D1
       DEC  R6
       JMP  B5SET
B5D1   LI   R0,5
       JMP  B5SET
B5F    CI   R0,>0F
       JNE  B5SET
       LI   R0,6
B5SET  SWPB R0
       MOVB R0,@S9+2(R5)
       SWPB R0
       INC  R9
       ANDI R9,>00FF
       BL   @SUB89
       LI   R0,>F000
       MOVB R0,@S9+4(R5)
       LI   R0,>7700
       MOVB R0,@S9+11(R5)
       CLR  R0
       MOVB R0,@S9+12(R5)
       MOVB R0,@S9+13(R5)
       MOVB R0,@S9+14(R5)
B5N    AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B5
       AI   R5,>80
       CI   R5,>3D00
       JL   B5
       BL   @SUB92
*      room 3Dh trades places with a random room 1Ch-2Fh,
*      room 3Eh with a random room 32h-3Ah
B6     BL   @GETRND
       ANDI R0,>2F
       CI   R0,>1C
       JL   B6
       MOV  R0,R2
       LI   R1,>3D
       BL   @SUB93
B7     BL   @GETRND
       ANDI R0,>3F
       CI   R0,>3B
       JHE  B7
       CI   R0,>32
       JL   B7
       MOV  R0,R2
       LI   R1,>3E
       BL   @SUB93
       BL   @SUB91
*      link the secret passages in pairs (sub_90)
       CLR  R8                 R8 = di
       CLR  R9                 R9 = bx
       LI   R5,>0180
B8     CLR  R0
       MOVB @S9(R5),R0
       CI   R0,>2000
       JNE  B8N
       MOVB @S9+2(R5),R0
       CI   R0,>0E00
       JNE  B8N
       MOV  R9,R0
       ANDI R0,>00FF           bl = 0?
       JNE  B8PAIR
       MOVB @S9+8(R5),R9       bx = s9[si+1] + 256*s9[si+8]
       MOVB @S9+1(R5),@WS+19   (low byte of R9)
       MOV  R5,R8
       JMP  B8N
B8PAIR MOVB @WS+19,@S9+9(R5)
       MOVB R9,@S9+10(R5)
       MOVB @S9+1(R5),@S9+9(R8)
       MOVB @S9+8(R5),@S9+10(R8)
       CLR  R9
       CLR  R8
B8N    AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B8
       AI   R5,>80
       CI   R5,>4000
       JL   B8
       MOV  R9,R0
       ANDI R0,>00FF
       JEQ  B9
       CLR  R0
       MOVB R0,@S9+2(R8)       an unpaired passage is emptied
*      put the bomb in a closet on the middle floor
B9     LI   R5,>1080
B9A    CLR  R0
       MOVB @S9(R5),R0
       CI   R0,>2000
       JNE  B9N
       MOVB @S9+2(R5),R0
       CI   R0,>0A00
       JL   B9SET
B9N    AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B9A
       AI   R5,>80
       CI   R5,>2400
       JL   B9A
       LI   R5,>1080           none free: the first closet from 1080h
B9F    CLR  R0
       MOVB @S9(R5),R0
       CI   R0,>2000
       JEQ  B9SET
       AI   R5,>10
       MOV  R5,R0
       ANDI R0,>00FF
       JNE  B9F
       AI   R5,>80
       ANDI R5,>3FFF
       JMP  B9F
B9SET  LI   R0,>0F00
       MOVB R0,@S9+2(R5)
       BL   @RESETV
*      door combinations
       LI   R6,7
B10    BL   @GETRND
       MOV  R0,R0
       JEQ  B10
       SWPB R0
       MOVB R0,@C_V4C7(R6)
       DEC  R6
       JLT  B11
       JMP  B10
B11    BL   @SETDEF
       BL   @RESETV            TI: keeps the skill level (A keeps it)
       CLR  R0
       MOVB R0,@C_START_KEY
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB89: closet R5 with contents R0 gets a lock / amount.
* Keeps R5-R9.
*---------------------------------------------------------------
SUB89  DECT R10
       MOV  R11,*R10
       LI   R3,>0100
       MOVB R3,@S9+3(R5)
       MOV  R0,R0
       JNE  S89A
       CLR  R3
       MOVB R3,@S9+3(R5)
       JMP  S89X
S89A   CI   R0,3
       JNE  S89C
*      passes: a random set with few enough bits for this skill level
S89B   BL   @GETRND
       ANDI R0,>1F
       JEQ  S89B
       CLR  R3                 R3 = bits set in R0
       MOV  R0,R4
       LI   R1,5
S89BC  SRL  R4,1
       JNC  S89BN
       INC  R3
S89BN  DEC  R1
       JNE  S89BC
       CLR  R4
       MOVB @C_SKILL_LEVEL,R4
       SWPB R4
       CLR  R1
       MOVB @T_SKILL(R4),R1    V3536[skill]
       SWPB R1
       C    R3,R1
       JHE  S89B
       SWPB R0
       MOVB R0,@S9+3(R5)
       JMP  S89X
S89C   CI   R0,3
       JH   S89X
       MOV  R0,R3
       DEC  R3
       MOV  R3,R4
       SLA  R3,2
       A    R4,R3              (contents - 1) * 5
       CLR  R4
       MOVB @C_SKILL_LEVEL,R4
       SWPB R4
       A    R4,R3
       CLR  R4
       MOVB @T_SKILL+5(R3),R4  V353B[di]
       SWPB R4
S89D   BL   @GETRND
       C    R0,R4
       JHE  S89D
       SWPB R0
       MOVB R0,@S9+3(R5)
S89X   MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB91: every closet records which room it is in
*---------------------------------------------------------------
SUB91  LI   R1,>0180
       LI   R2,>0100           R2 high byte = room
S91    CLR  R0
       MOVB @S9(R1),R0
       CI   R0,>2000
       JNE  S91N
       MOVB R2,@S9+8(R1)
S91N   AI   R1,>10
       MOV  R1,R0
       ANDI R0,>00FF
       JNE  S91
       AI   R1,>80
       AI   R2,>0100
       CI   R1,>4000
       JL   S91
       RT

*---------------------------------------------------------------
* SUB92: shuffle rooms 2-39h. Changes R0-R4, R6.
*---------------------------------------------------------------
SUB92  DECT R10
       MOV  R11,*R10
       LI   R6,2
S92    BL   @GETRND
       MOV  R6,R1
       ANDI R1,1
       SLA  R0,1
       SOC  R1,R0
       LI   R1,1
       XOR  R1,R0
       ANDI R0,>3F
       CI   R0,>3A
       JHE  S92
       CI   R0,2
       JL   S92
       MOV  R0,R1
       MOV  R6,R2
       BL   @SUB93
       INC  R6
       CI   R6,>3A
       JL   S92
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB93: swap the contents of rooms R1 and R2, except bytes
* 49h-4Eh (the exits). Changes R0-R4.
*---------------------------------------------------------------
SUB93  MOV  R1,R3
       SWPB R3
       AI   R3,S9
       MOV  R2,R4
       SWPB R4
       AI   R4,S9
       LI   R0,>49
S93A   MOVB *R3,R1
       MOVB *R4,*R3+
       MOVB R1,*R4+
       DEC  R0
       JNE  S93A
       AI   R3,6
       AI   R4,6
       LI   R0,>B1
S93B   MOVB *R3,R1
       MOVB *R4,*R3+
       MOVB R1,*R4+
       DEC  R0
       JNE  S93B
       RT

*---------------------------------------------------------------
* variables: RESTV (restoreVariables), RESETV (resetVars),
* SETDEF (setDefaults), ASSIGN (assignKeysNPasses)
*---------------------------------------------------------------
RESTV  LI   R1,S9+4
       LI   R2,C_NUM_BOMBS
       LI   R3,>F0
RVLP   MOVB *R1+,*R2+
       DEC  R3
       JNE  RVLP
       RT

RESETV DECT R10
       MOV  R11,*R10
       MOVB @C_SKILL_LEVEL,R4
       BL   @RESTV
       MOVB R4,@C_SKILL_LEVEL
       MOV  *R10+,R11
       RT

SETDEF DECT R10
       MOV  R11,*R10
       BL   @ASSIGN
       LI   R0,36*256
       MOVB R0,@C_V4E5
       LI   R0,3*256
       MOVB R0,@C_NUM_BOMBS
       LI   R0,1*256
       MOVB R0,@C_ROOM_INDEX
       MOVB R0,@C_V4EB
       LI   R0,100*256
       MOVB R0,@C_MARKS
SDPAS  BL   @GETRND
       ANDI R0,>1F
       JEQ  SDPAS
       SWPB R0
       MOVB R0,@C_PASSES
       LI   R0,10*256
       MOVB R0,@C_BULLETS
       CLR  R0
       MOVB R0,@C_V4EE
       MOVB R0,@C_V4EE+1
       MOV  *R10+,R11
       RT

ASSIGN DECT R10
       MOV  R11,*R10
       BL   @RBITS
       MOV  R0,R3              keys
       SWPB R0
       MOVB R0,@C_KEYZ
ASP    BL   @RBITS
       C    R0,R3
       JEQ  ASP
       MOV  R0,R4              passes
       SWPB R0
       MOVB R0,@C_PASSEZ
ASX    BL   @RBITS
       C    R0,R3
       JEQ  ASX
       C    R0,R4
       JEQ  ASX
       SWPB R0
       MOVB R0,@C_V4FE
       MOV  *R10+,R11
       RT

*****************************************************************
* cartridge banks
*****************************************************************
* FARB: R0 high byte = byte R2 of the data set starting at bank
* select address R1. Changes R0-R2. Returns to the current code bank.
FARB   MOV  R2,R0
       SRL  R0,13
       SLA  R0,1
       A    R0,R1
       ANDI R2,>1FFF
       AI   R2,>6000
       B    @FARBR

* FARCPY: copy R3 bytes from offset R4 of the data set starting at
* bank select address R1 to R2. Changes R0-R8.
FARCPY DECT R10
       MOV  R11,*R10
       MOV  R1,R8
FCLP   MOV  R4,R1
       SRL  R1,13
       SLA  R1,1
       A    R8,R1              bank of this chunk
       MOV  R4,R5
       ANDI R5,>1FFF
       LI   R6,>2000
       S    R5,R6              bytes left in this bank
       AI   R5,>6000
       C    R6,R3
       JLE  FC2
       MOV  R3,R6
FC2    A    R6,R4
       S    R6,R3
       BL   @FARCR
       MOV  R3,R3
       JNE  FCLP
       MOV  *R10+,R11
       RT


* VDP registers 0-7: Graphics II, 16K, display off, 16x16 sprites,
* name >1800, colors >2000, patterns >0000, sprite attributes
* >1B00, sprite patterns >3800, black backdrop
VREGS  BYTE >02,>82,>06,>9F,>03,>36,>07,>01     three pattern tables, one color table

       COPY "gen/walls.asm"
       COPY "gen/font.asm"
       COPY "gen/sprites.asm"
       COPY "gen/pictures.asm"
       COPY "gen/clusters.asm"



*---------------------------------------------------------------
* bank access routines: kept here, run from the scratchpad
* (code in bank 0 disappears while another bank is selected)
*---------------------------------------------------------------
FARSRC XORG FARRAM
* FARBR: select bank R1, R0 high byte = byte at R2, back to bank 0
FARBR  CLR  *R1
       MOVB *R2,R0
       MOV  @CURBNK,R1
       CLR  *R1
       RT
* FARCR: select bank R1, copy R6 bytes from R5 to R2, back to bank 0
FARCR  CLR  *R1
FCR1   MOVB *R5+,*R2+
       DEC  R6
       JNE  FCR1
       MOV  @CURBNK,R1
       CLR  *R1
       RT
FAREND

*****************************************************************
* bank 1: game logic translated from the Rust port
*****************************************************************
       BANK 1
       COPY "rooms.asm"
       COPY "logic.asm"
       COPY "screen.asm"
       COPY "items.asm"
       COPY "objects.asm"
       COPY "info.asm"

*****************************************************************
* bank 2: text output and the messages
*****************************************************************
       BANK 2
       COPY "text.asm"
       COPY "gen/tables2.asm"
       COPY "stamps.asm"
       COPY "sound.asm"
       COPY "keys.asm"

*****************************************************************
* bank 3: player actions
*****************************************************************
       BANK 3
       COPY "actions.asm"
       COPY "guardturn.asm"
       COPY "redraw.asm"
       COPY "exits.asm"

*****************************************************************
* bank 4: the officers, new guards, the main loop
*****************************************************************
       BANK 4
       COPY "officers.asm"
       COPY "mainloop.asm"
       COPY "help.asm"
       COPY "telegram.asm"

*****************************************************************
* bank 5: searching, closets, dragging bodies
*****************************************************************
       BANK 5
       COPY "search.asm"
       COPY "start.asm"
       COPY "save.asm"
       COPY "disk.asm"

       END
