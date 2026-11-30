*****************************************************************
* The title screen, the menu, starting a game
* (bcw-rust: core.rs loc_411, loc_8; menu.rs new_game_prep)
*****************************************************************

* the title text (a placeholder for Greg's title art)
TITTXT TEXT 'BEYOND CASTLE WOLFENSTEIN 2D'
       BYTE 0
       EVEN

*---------------------------------------------------------------
* TITLE (loc_411): the title; Return starts the menu, otherwise
* the demo starts after about 5.5 seconds
*---------------------------------------------------------------
TITLE  LI   R10,>A100
       BL   @FARCAL
       DATA CLS,>6002
       CLR  R0                 TI: the PC's title picture, if no game
       BL   @FARCAL            is saved (Greg, Nov 2026)
       DATA PICON,>6000
       MOV  R0,R0
       JEQ  TIT0
       LI   R3,546             Return, or 30 s without a key (Greg,
       BL   @FARCAL            Nov 2026; the PC: about 5.5 s)
       DATA PICWT,>6000
       BL   @FARCAL
       DATA PICOFF,>6000
       JMP  TIT5
TIT0
       LI   R4,>0C06           row 12, column 6 (TI row 11, column 2)
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R8,TITTXT
TIT1   MOVB *R8+,R0
       JEQ  TIT2
       DECT R10
       MOV  R8,*R10
       BL   @FARCAL
       DATA TTYPE,>6004
       MOV  *R10+,R8
       JMP  TIT1
TIT2   LI   R3,546             30 s without a key (as PICWT)
       CLR  R8                 the key (0 = none)
TIT3   DECT R10
       MOV  R3,*R10
       LI   R0,>0100
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  TIT4
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CB   @WS+3,@HCR
       JNE  TIT6
       MOV  *R10+,R3
       LI   R8,>0D00
       JMP  TIT5
TIT6   LI   R0,546             another key: the wait starts again
       MOV  R0,*R10
TIT4   BL   @TTICK
       MOV  *R10+,R3
       DEC  R3
       JNE  TIT3
TIT5   MOVB R8,@WS+3
*---------------------------------------------------------------
* LOC8: start a game (AL = CR) or the demo (AL = 0)
*---------------------------------------------------------------
LOC8   MOVB @WS+3,@C_START_KEY
*      restore_sectors_d00: the data segment 0000-2FFF is in ROM and
*      never written, so there is nothing to restore
       BL   @FARCAL
       DATA CLS,>6002
       BL   @NGPREP
       MOVB @C_ROOM_INDEX,@WS+3
       BL   @FARCAL
       DATA LOADRM,>6002
       BL   @FARCAL
       DATA SUB79,>6002
       BL   @FARCAL
       DATA REFRSH,>6006
       BL   @FARCAL
       DATA MLOOP,>6008

HCR    BYTE >0D
HESC   BYTE >1B
HSA    BYTE 'a'
HUA    BYTE 'A'
HSH    BYTE 'h'
HUH    BYTE 'H'
SKLOK  EQU  >B3FA              >A5nn: the current skill level nn
HSI    BYTE 'i'
HUI    BYTE 'I'
H3CS   BYTE >3C
HFFS   BYTE >FF
       EVEN

*---------------------------------------------------------------
* NGPREP (new_game_prep): the demo, or the menu
*---------------------------------------------------------------
NGPREP DECT R10
       MOV  R11,*R10
       CLR  @RFQ               (and no wall flash being undone, redraw.asm)
       CLR  @HEILT             (no Heil yet, officers.asm)
       CLR  @TOWE              TI: no step owed yet (MAME starts with junk
*                              here: up to 255 ticks, 14 s, without a turn
*                              for the player after D; Nov 2026)
       MOVB @C_START_KEY,R0
       JNE  L335
       LI   R0,>1E00           the demo: the built-in bunker
       MOVB R0,R3
       LI   R1,DSBK            restore_sectors_900 (from the ROM copy)
       LI   R4,>3004
       LI   R2,S9+4
       LI   R3,>3FFC
       BL   @FARCAL
       DATA FARCPY,>6000
       LI   R3,>1E00
       BL   @FARCAL
       DATA RESETV,>6000
       LI   R0,>0500           demoKeyPtr = 4005h
       MOVB R0,@C_DEMO_KEY_PTR
       LI   R0,>4000
       MOVB R0,@C_DEMO_KEY_PTR+1
       LI   R0,>0500           rndPtr = 4205h
       MOVB R0,@C_RND_PTR
       LI   R0,>4200
       MOVB R0,@C_RND_PTR+1
       B    @NGXD              (the demo leaves the skill level alone)
L335   SETO R0                 the menu
       MOVB R0,@C_MENU_SELECT
       C    @SVMAG,@MAGIC      no game in memory, one on DSK1: its
       JEQ  L335S              variables from the start of it, which is
       C    @SVDISK,@MAGIC     in memory (disk.asm DLOAD, main.asm
       JNE  L335S              PICON); D reads the whole game (Greg,
       BL   @LOADHD            Nov 2026: no disk wait for the menu)
L335S  BL   @LOADSV            load_saved_game (from memory)
       LI   R1,>0201
       LI   R2,4
       LI   R3,>0901
       CLR  R4
       BL   @FARCAL
       DATA RESTV,>6000
       MOV  @SKLOK,R0          TI: the current skill level (SKLOK: >A5 and
       MOV  R0,R1              the level, set as each game starts and by
       ANDI R1,>FF00           a win, exits.asm ENDGM); the PC reloads it
       CI   R1,>A500           here, so a win's next level was lost; the
       JNE  L335K              first menu after power-up: the saved
       SWPB R0                 game's (Greg, Nov 2026)
       MOVB R0,@C_SKILL_LEVEL
L335K  CB   @C_RESUME_GAME,@H3CS
       JNE  L336
       BL   @FARCAL            a won game goes on with a new bunker
       DATA LOC347,>6000
       B    @NGX
L336   BL   @TIMENU            the TI menu (32 columns)
       LI   R4,>0205           the skill level: TI row 1, column 1
       BL   @FARCAL
       DATA LOCATE,>6002
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       AI   R2,>60
       BL   @FARCAL
       DATA PRTMSG,>6004
*      loc_337: the PC's monitor line is left out on the TI
L336A  BL   @FARCAL
       DATA GETAKY,>6004
L339   LI   R0,>0100           wait for a key
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JEQ  L339K
       BL   @FARCAL            seed the generator while we wait
       DATA GETRND,>6000
       JMP  L339T
L339K  CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CB   @WS+3,@HCR
       JNE  L341
       MOVB @C_MENU_SELECT,R0  loc_343: Return
       CB   R0,@HFFS
       JEQ  L339T
       MOVB R0,@BL
       CLR  R7
       MOVB R0,@WS+15
       CI   R7,1
       JLT  CHOICA
       JEQ  CHOICB
       CI   R7,2
       JEQ  CHOICC
       CI   R7,3
       JEQ  CHOICD
       B    @CHOICE            E: the custom bunker
L339T  JMP  L339
CHOICB CLR  R0
       MOVB R0,@C_SKILL_LEVEL
CHOICA LI   R0,>3C00
       MOVB R0,@C_RESUME_GAME
       BL   @FARCAL
       DATA LOC347,>6000
       JMP  NGX
CHOICC LI   R3,>0D00           C: the same bunker every time
       MOVB @WS+6,R0           load_sectors: register effects
       AI   R0,>0400
       MOVB R0,R3
       ORI  R3,1
       LI   R1,>0208
       LI   R2,>4004
       CLR  R4
       LI   R6,5
       DECT R10
       MOV  R3,*R10
       LI   R1,OPTCBK          optionc.dat -> 900:4
       CLR  R4
       LI   R2,S9+4
       LI   R3,>3FFC
       BL   @FARCAL
       DATA FARCPY,>6000
       MOV  *R10+,R3
       LI   R1,>0208
       LI   R2,>4004
       CLR  R4
       LI   R6,5
       BL   @FARCAL
       DATA RESETV,>6000
       CLR  R0
       MOVB R0,@C_RESUME_GAME
       BL   @FARCAL
       DATA SETDEF,>6000
       JMP  NGX
CHOICD B    @CHDSK             D: resume the saved game (CHDSK: from
CHD1   LI   R3,>0900           DSK1 first, when only there)
       MOVB @WS+6,R0           load_sectors: register effects
       AI   R0,>0400
       MOVB R0,R3
       ORI  R3,1
       BL   @LOADSV
       BL   @FARCAL
       DATA RESTV,>6000
       LI   R1,>0208
       LI   R2,>4004
       CLR  R4
       LI   R6,5
       CLR  R0
       MOVB R0,@C_RESUME_GAME
       JMP  NGX
L341   CB   @WS+3,@HESC
       JNE  L341A
       BLWP @>0000             Esc: back to the TI title screen
L341A  JMP  HKEY              H: the help screen
L341G  CLR  R0
       MOVB @WS+3,R0
       CB   R0,@HUA            A-E also work with Alpha Lock on
       JL   L341B
       CI   R0,'E'*256
       JH   L341B
       AI   R0,>2000
L341B  SB   @HSA,R0
       MOVB R0,@WS+3
       CI   R0,>0300
       JH   L341X
       JNE  L341C
       CB   @C_RESUME_GAME,@HFFS
       JNE  L339T
L341C  BL   @DRWSEL
       LI   R4,>1305           TI row 18, column 1 (below E's box)
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>65             "Press return to begin..."
       BL   @FARCAL
       DATA PRTMSG,>6004
       B    @L339
L341X  B    @ECHK              E (start.asm's end)
NGX    CLR  R0                 TI: a game starts: its skill level is the
       MOVB @C_SKILL_LEVEL,R0  current one (SKLOK)
       SWPB R0
       ORI  R0,>A500
       MOV  R0,@SKLOK
NGXD   MOV  *R10+,R11
       RT
* HKEY: H shows the help screen, then the menu again; other keys go on
HKEY   CB   @WS+3,@HSH
       JEQ  HKEY1
       CB   @WS+3,@HUH
       JEQ  HKEY1
       CB   @WS+3,@HSI
       JEQ  HKEYI
       CB   @WS+3,@HUI
       JEQ  HKEYI
       JMP  L341G
HKEYI  BL   @FARCAL            the info screen (info.asm, bank 1)
       DATA TIINFO,>6002
       JMP  HKEY0
HKEY1  BL   @FARCAL            the help screen (help.asm, bank 4)
       DATA TIHELP,>6008
HKEY0  BL   @FARCAL
       DATA CLS,>6002
       BL   @TIMENU            the menu again
       LI   R4,>0205           the skill level: TI row 1, column 1
       BL   @FARCAL
       DATA LOCATE,>6002
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       AI   R2,>60
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOVB @C_MENU_SELECT,R0
       CB   R0,@HFFS
       JEQ  HKEY2
       MOVB R0,@WS+3           the box and the Press ENTER line again
       JMP  L341C
HKEY2  B    @L339

*---------------------------------------------------------------
* DRWSEL (draw_selection_border): the box around option AL
*---------------------------------------------------------------
DRWSEL DECT R10
       MOV  R11,*R10
       MOVB @WS+3,R0
       DECT R10
       MOV  R0,*R10            the new choice
       ANDI R2,>00FF
       CLR  R0
       MOVB R0,@C_XPOS
       MOVB R0,@C_XPOS+1
       CLR  R7
       MOVB @C_MENU_SELECT,@WS+15
       CI   R7,>FF
       JEQ  L394
       DECT R10
       MOV  R7,*R10
       CLR  R9                 erase the old box on the TI
       BL   @TIBOX
       MOV  *R10+,R7
       SLA  R7,1               erase the old box
       MOV  R7,R2
       MOVB @C_V35EF+1(R7),R6
       MOVB @C_V35EF(R7),@WS+13
       CLR  R4
       LI   R0,>2000
       LI   R8,>28
       BL   @DSRUN
       LI   R9,2
DSE1   LI   R0,>2000
       BL   @DSONE
       AI   R4,>4C
       LI   R0,>2000
       BL   @DSONE
       DEC  R9
       JNE  DSE1
       LI   R0,>2000
       LI   R8,>28
       BL   @DSRUN
L394   MOV  *R10+,R0           loc_394: draw the new box
       MOVB R0,@C_MENU_SELECT
       CLR  R7
       MOVB R0,@WS+15
       DECT R10
       MOV  R7,*R10
       LI   R9,1               draw the new box on the TI
       BL   @TIBOX
       MOV  *R10+,R7
       SLA  R7,1
       MOV  R7,R2
       MOVB @C_V35EF+1(R7),R6
       MOVB @C_V35EF(R7),@WS+13
       CLR  R4
       LI   R0,>0F00
       BL   @DSONE
       LI   R0,>1100
       LI   R8,>26
       BL   @DSRUN
       LI   R0,>1000
       BL   @DSONE
       LI   R9,2
DSE2   LI   R0,>2E00
       BL   @DSONE
       AI   R4,>4C
       LI   R0,>2E00
       BL   @DSONE
       DEC  R9
       JNE  DSE2
       LI   R0,>1200
       BL   @DSONE
       LI   R0,>1100
       LI   R8,>26
       BL   @DSRUN
       LI   R0,>0E00
       BL   @DSONE
       CLR  R3
       MOV  *R10+,R11
       RT
* DSONE: draw glyph R0 high; DSRUN: R8 times
DSONE  MOVB R0,@WS+3
       DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R9,*R10
       BL   @FARCAL
       DATA DRAW2S,>6002
       MOV  *R10+,R9
       MOV  *R10+,R11
       RT
DSRUN  DECT R10
       MOV  R11,*R10
DSR1   DECT R10
       MOV  R0,*R10
       DECT R10
       MOV  R8,*R10
       BL   @DSONE
       MOV  *R10+,R8
       MOV  *R10+,R0
       DEC  R8
       JNE  DSR1
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* The TI menu: the PC's 40-column menu rewrapped for 32 columns
*---------------------------------------------------------------
* TIPRT: text R8 (ends with 0) at TI cell R0 (row * 32 + column)
TIPRT  AI   R0,>5800           name table >1800, write
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
TIP1   MOVB *R8+,R0
       JEQ  TIPX
       AI   R0,>2000           pattern 64 + (character - 32)
       MOVB R0,@VDPWD
       JMP  TIP1
TIPX   RT

* TIMENU: the menu lines; D only when a game is saved
TIMENU DECT R10
       MOV  R11,*R10
       LI   R9,MNUTXT
       BL   @TILIST
       BL   @FARCAL            TI: the headings in light blue, the help
       DATA MNUCOL,>6002       and info lines (info.asm, Greg, Nov 2026)
TIM2   CB   @C_RESUME_GAME,@HFFS
       JNE  TIM3
       LI   R0,13*32
       LI   R8,MNUD
       BL   @TIPRT
TIM3   BL   @ZAVAIL            E only with a custom bunker
       JEQ  TIMX
       LI   R0,15*32
       LI   R8,MNUE
       BL   @TIPRT
TIMX   MOV  *R10+,R11
       RT
* TILIST: the lines at R9 (cell, text ending with 0; cell -1 ends it)
TILIST DECT R10
       MOV  R11,*R10
TIL1   MOV  *R9+,R0
       JLT  TILX
       MOV  R9,R8
       BL   @TIPRT
       MOV  R8,R9
       INC  R9
       ANDI R9,>FFFE
       JMP  TIL1
TILX   MOV  *R10+,R11
       RT


MNUTXT DATA 160
       TEXT ' A) New game with a new bunker,'
       BYTE 0
       EVEN
       DATA 192
       TEXT '    keep current skill level.'
       BYTE 0
       EVEN
       DATA 256
       TEXT ' B) New game with a new bunker,'
       BYTE 0
       EVEN
       DATA 288
       TEXT '    skill level one.'
       BYTE 0
       EVEN
       DATA 352
       TEXT ' C) New game with same bunker.'
       BYTE 0
       EVEN
       DATA -1
MNUE   TEXT ' E) New game, custom bunker.'
       BYTE 0
MNUD   TEXT ' D) Resume game in progress.'
       BYTE 0
       EVEN

* TIBOX: the box around option R7 (0-3); R9 = 1 draw, 0 erase.
* Boxes: A rows 4-7, B rows 7-10, C rows 10-12, D rows 12-14, E rows
* 14-16.
BOXTOP BYTE 4,7,10,12,14
BOXIN  BYTE 2,2,1,1,1
       EVEN
TIBOX  DECT R10
       MOV  R11,*R10
       CLR  R3
       MOVB @BOXTOP(R7),@WS+7  R3 = the top row
       CLR  R5
       MOVB @BOXIN(R7),@WS+11  R5 = rows inside
       LI   R1,'+'*256         corners and lines (placeholders)
       LI   R2,'-'*256
       LI   R4,'|'*256
       MOV  R9,R9
       JNE  TIB1
       LI   R1,' '*256
       LI   R2,' '*256
       LI   R4,' '*256
TIB1   BL   @TIBHOR            the top line
TIB2   INC  R3                 the sides
       MOV  R3,R0
       SLA  R0,5
       MOV  R4,R6
       BL   @TIBPUT
       MOV  R3,R0
       SLA  R0,5
       AI   R0,31
       BL   @TIBPUT
       DEC  R5
       JNE  TIB2
       INC  R3                 the bottom line
       BL   @TIBHOR
       MOV  *R10+,R11
       RT
* TIBHOR: a line at row R3: corner, 30 x line, corner
TIBHOR DECT R10
       MOV  R11,*R10
       MOV  R3,R0
       SLA  R0,5
       MOV  R1,R6
       BL   @TIBPUT
       LI   R8,30
TIBH1  INC  R0
       MOV  R2,R6
       BL   @TIBPUT
       DEC  R8
       JNE  TIBH1
       INC  R0
       MOV  R1,R6
       BL   @TIBPUT
       MOV  *R10+,R11
       RT
* TIBPUT: character R6 high at TI cell R0 (R0 kept)
TIBPUT DECT R10
       MOV  R0,*R10
       AI   R0,>5800
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       MOV  R6,R0
       AI   R0,>2000
       MOVB R0,@VDPWD
       MOV  *R10+,R0
       RT

* ECHK: E, when there is a custom bunker
ECHK   CI   R0,>0400
       JNE  ECHKN
       BL   @ZAVAIL
       JEQ  ECHKN
       B    @L341C
ECHKN  B    @L339
* ZAVAIL: a custom bunker, on the disk (DSK1.OPTIONZ) or the cartridge
* (optionz.dat)? Not equal: yes. Changes R8.
ZAVAIL MOV  @ZDISK,R8
       JNE  ZAV1
       LI   R8,OPTZBK
       MOV  R8,R8
ZAV1   RT
* CHOICE (E): a new game with the custom bunker, like C: the disk's
* copy first (disk.asm ZLOAD), else the cartridge's
CHOICE LI   R3,>0D00
       MOVB @WS+6,R0           load_sectors: register effects
       AI   R0,>0400
       MOVB R0,R3
       ORI  R3,1
       LI   R1,>0208
       LI   R2,>4004
       CLR  R4
       LI   R6,5
       DECT R10
       MOV  R3,*R10
       MOV  @ZDISK,R0
       JEQ  CHE1
       BL   @ZLOAD
       LI   R0,>81C2           the screen on (ZLOAD blanks it)
       BL   @VWTR
       MOV  @ZERR,R0
       JEQ  CHE2
CHE1   LI   R1,OPTZBK          optionz.dat -> 900:4
       MOV  R1,R1
       JEQ  CHE3
       CLR  R4
       LI   R2,S9+4
       LI   R3,>3FFC
       BL   @FARCAL
       DATA FARCPY,>6000
CHE2   MOV  *R10+,R3
       LI   R1,>0208
       LI   R2,>4004
       CLR  R4
       LI   R6,5
       BL   @FARCAL
       DATA RESETV,>6000
       CLR  R0
       MOVB R0,@C_RESUME_GAME
       BL   @FARCAL
       DATA SETDEF,>6000
       B    @NGX
CHE3   INCT R10                not there after all: the menu again
       BL   @FARCAL
       DATA CLS,>6002
       SETO R0
       MOVB R0,@C_MENU_SELECT
       B    @L336

* CHDSK (menu D): the saved game only on DSK1 (the menu showed its
* variables, LOADHD): read it now (Greg, Nov 2026: the disk wait comes
* with D, not with the menu)
CHDSK  C    @SVMAG,@MAGIC
       JEQ  CHDX
       BL   @DREAD
       LI   R0,>81C2           (the screen on again)
       BL   @VWTR
       C    @SVMAG,@MAGIC
       JEQ  CHDX
       CLR  R0                 not read: the menu again, without D
       MOVB R0,@S9+4+C_RESUME_GAME-C_NUM_BOMBS
       B    @L335
CHDX   B    @CHD1
