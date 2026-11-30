*****************************************************************
* Player actions: bribing, the inventory, the bomb, firing
* (bcw-rust: guards.rs, main_loop.rs, items.rs)
*****************************************************************

*---------------------------------------------------------------
* BRIBE (bribe_guard): BL = pass number 0-4, or 5 = money
*---------------------------------------------------------------
BRIBE  DECT R10
       MOV  R11,*R10
       MOVB @C_V3809+1,R5      SI = v3809 (little-endian)
       MOVB @C_V3809,@WS+11
       CLR  R0
       MOVB @BL,R0
       CI   R0,>0500
       JNE  BRPASS
       MOVB @C_MARKS,R0        money
       JNE  BRM1
       LI   R0,>8000
       MOVB R0,@C_V381E
       MOVB R0,@C_V380C
       JMP  BRDOL
BRM1   BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0           R0 high = a (AL)
       JNE  BRM2
       LI   R0,19*256
BRM2   CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       CB   R0,@C_V386C(R2)
       JL   BRM3
       SRL  R0,1
       ANDI R0,>FF00
       JNE  BRM2
       LI   R0,19*256
       JMP  BRM2
BRM3   MOVB R0,R8              R8 high = ah (the bribe)
       CB   @C_MARKS,R8
       JHE  BRM4
       SB   @C_MARKS,@C_MARKS  not enough money
       LI   R0,>8000
       MOVB R0,@C_V381E
       MOVB R0,@C_V380C
       JMP  BRM5
BRM4   SB   R8,@C_MARKS
       MOVB @C_V59F(R5),R0
       AB   R8,R0
       CI   R0,>6500
       JL   BRM4A
       MOVB R8,R0
BRM4A  MOVB R0,@C_V59F(R5)
       CLR  R2
       MOVB @C_V4EB,@BL
       DEC  R2
       MOVB @C_KEYZ(R2),R0
       MOVB R0,@C_V381E
       MOVB R0,@C_V380B
BRM5   MOVB R8,R1              AH = the bribe
BRDOL  LI   R0,>2400           '$'
       JMP  BR529
BRPASS MOVB @C_PASSES,R0
       MOVB @C_V381F(R2),R13   (indexed by the whole BX)
       INV  R13
       SZCB R13,R0
       MOVB R0,@WS+3
       JEQ  BRX
       MOVB R0,@C_V381E
       MOVB @BL,R0
       AI   R0,>1400
BR529  MOVB R0,@WS+3           loc_529: show the pass / money
       DECT R10                TI: keep the glyph for TIBADG
       MOV  R0,*R10
       MOV  R1,R7
       MOVB @C_V4E5,@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       AI   R6,>280
       AI   R4,4
       MOV  R7,R1
       BL   @FARCAL
       DATA DRAW2S,>6002
       LI   R0,>1300
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       MOV  *R10+,R0           TI: show it by the player (the glyph)
       SWPB R0
       BL   @FARCAL
       DATA TIBADG,>6000
BRX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* FULINV (full_inventory)
*---------------------------------------------------------------
FULINV DECT R10
       MOV  R11,*R10
       CLR  R1
       CLR  R0
       MOVB R0,@C_V1F40
       MOVB R0,@C_V1F40+1
       MOVB R0,@C_V1F42
       MOVB R0,@C_V1F42+1
       MOVB R0,@C_V1F44
       LI   R4,>1700
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R9,FITAB
FILP   MOV  *R9+,R7            the item's variable (0 = done)
       JEQ  FIX
       MOV  *R9+,R8            where its number goes
       MOV  *R9+,R13           its message
       MOVB *R7,R0
       CI   R7,C_BOMB_SET
       JNE  FI1
       ANDI R0,>8000
FI1    MOVB R0,R0
       JEQ  FINX
       DECT R10
       MOV  R9,*R10
       MOV  R13,R2             BX = the message
       DECT R10
       MOV  R2,*R10
       DECT R10
       MOV  R8,*R10
       BL   @FARCAL
       DATA SUB68,>6002
       MOV  *R10+,R8
       MOV  *R10+,R2
       SWPB R0
       MOVB R0,*R8
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  *R10+,R9
FINX   JMP  FILP
FIX    MOV  *R10+,R11
       RT
FITAB  DATA C_NUM_DAGGERS,C_V1F40+1,>29
       DATA C_TOOLKITS,C_V1F42,>2A
       DATA C_AID_KITS,C_V1F42+1,>2B
       DATA C_BOMB_SET,C_V1F44,>2C
       DATA 0

*---------------------------------------------------------------
* SETBMB (set_bomb): drop / pick up / arm the bomb
*---------------------------------------------------------------
SETBMB DECT R10
       MOV  R11,*R10
       MOVB @C_V4E5,@CL
       MOVB @C_ROOM_INDEX,R3   CH
       ANDI R2,>00FF           BH = 0
       MOVB @C_BOMB_SET,R0
       JGT  SB2
       JEQ  SB2
       MOVB @C_V4DE,@BL        carrying it: put it down here
       MOVB @C_VF02(R2),@C_V4DF
       MOVB @CL,@C_V4F6
       MOVB R3,@C_V4F5
       MOVB @C_V4EB,@WS+3
       MOVB @WS+3,@C_V4F7
       LI   R0,>0100
       MOVB R0,@C_BOMB_SET
       LI   R0,>2000
       MOVB R0,@C_V10B7
       MOVB R0,@C_V10B9
       JMP  SBDONE
SB2    MOVB @C_NUM_BOMBS,R0
       JNE  SB3
       LI   R2,>47
       BL   @FARCAL
       DATA LPRT,>6002
       JMP  SBX
SB3    CB   @C_V4F5,R3
       JNE  SBX
       CB   @C_V4F6,@CL
       JNE  SBX
       MOVB @C_GUN_DIR,@BL     pick it up
       MOVB @C_VF02(R2),@WS+3
       CB   @WS+3,@C_V4DF
       JEQ  SB4
       SB   @C_GUN_DIR,@C_GUN_DIR
SB4    LI   R0,>8000
       MOVB R0,@C_BOMB_SET
       CLR  R0
       MOVB R0,@WS+3
       MOVB R0,@C_V4F5
       MOVB R0,@C_V4F7
       MOVB R0,@C_V4F6
       MOVB R0,@C_V4DF
SBDONE BL   @FARCAL
       DATA SUB72,>6002
SBX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SHOOT (shoot, the L key)
*---------------------------------------------------------------
SHOOT  MOVB @C_GUN_DIR,R0
       JEQ  SHX
       MOVB @C_V4D9,R0
       JEQ  FIREGN
SHX    RT

*---------------------------------------------------------------
* FIREGN (fire_gun)
*---------------------------------------------------------------
FIREGN DECT R10
       MOV  R11,*R10
       MOVB @C_BULLETS,R0
       JNE  FG1
       LI   R0,>1D00           out of bullets: a click
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SPKHI,>6004
       JMP  FGX
FG1    CLR  R2
       MOVB @C_V4E5,@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       CLR  R2
       MOVB @C_GUN_DIR,@BL
       MOVB @WS+9,R0           DL += v8b6[gun_dir]
       AB   @C_V8B6(R2),R0
       MOVB R0,@WS+9
       SLA  R2,1
       MOVB @C_V8C2+1(R2),R0   DI += v8c2[gun_dir] (a word)
       MOVB @C_V8C2(R2),@WS+1
       A    R0,R6
       BL   @MODSPR
       DECT R10
       MOV  R6,*R10
       DECT R10
       MOV  R4,*R10
       LI   R0,>7100           the bang
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       MOV  *R10+,R4
       MOV  *R10+,R6
       MOVB @C_GUN_DIR,R0      the gun direction,
       MOVB @C_V4E5,@WS+1      the shooter: the player
       BL   @FARCAL            TI: the flash for one tick
       DATA FLSHON,>6000
       BL   @FARCAL
       DATA GUNSND,>6004
       BL   @TTICK
       LI   R0,>1B00           erase it
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       BL   @FARCAL
       DATA FLSHOF,>6000
       BL   @FARCAL
       DATA SUB104,>6002
       MOVB @C_BULLETS,R0
       AI   R0,->100
       MOVB R0,@C_BULLETS
       MOVB @C_V4E5,@BL
       MOVB @C_GUN_DIR,@WS+3
       BL   @FARCAL
       DATA COLDET,>6002
       MOVB @WS+3,R0
       JGT  FGX
       JEQ  FGX
       ANDI R1,>00FF           SI = AL
       MOV  R1,R5
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       CI   R0,>5000
       JL   FGX                missed
       MOVB @C_V598(R5),@BL
       CLR  R0
       MOVB @C_V597(R5),R0
       MOVB R0,@WS+3
       MOV  *R10+,R11
       CI   R0,>1000
       JNE  FGT1
       JMP  DEADGY
FGT1   CI   R0,>2000
       JNE  FGT2
       B    @LOC156
FGT2   CI   R0,>5000
       JNE  FGT3
       JMP  LOC575
FGT3   RT
FGX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* MODSPR (modify_sprite): the PC saves the screen cell under the
* bang into glyph 1Bh; on the TI the bang is drawn by the tile
* layer instead, so nothing is saved here (V1274-V1283, cs 1457h-1466h, are
* left out of the oracle check)
*---------------------------------------------------------------
MODSPR RT

*---------------------------------------------------------------
* DEADGY (dead_guy): guard SI was shot
*---------------------------------------------------------------
DEADGY DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB153,>6002
       BL   @FARCAL
       DATA SUB141,>6002
       BL   @FARCAL
       DATA GETRND,>6000
       CLR  R0
       MOVB @FSF,R7
       JNE  DG1
       LI   R0,>0600
DG1    MOV  *R10+,R11
       JMP  ASDFG
* sub_134: stabbed
SUB134 LI   R0,>0600
* asdfg: queue the scream, then the guard becomes a body
ASDFG  MOVB R0,@WS+3
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA QUEUE,>6002
       MOV  *R10+,R11
       CB   @C_V599(R5),@HFFB
       JNE  LOC571
       RT
HFFB   BYTE >FF
       EVEN

*---------------------------------------------------------------
* LOC571: guard SI becomes a body
*---------------------------------------------------------------
LOC571 DECT R10
       MOV  R11,*R10
       LI   R0,>4000
       MOVB R0,@C_V597(R5)
       CLR  R0
       MOVB R0,@C_V59A(R5)
       CLR  R2
       MOVB @C_V598(R5),@BL
       MOVB R0,@C_V54F(R2)
       DECT R10
       MOV  R5,*R10
       BL   @FARCAL
       DATA SUB135,>6002
       MOV  *R10+,R7           the guard
       MOVB @C_V598(R7),R0
       AI   R0,>0800
       MOVB R0,@BL
       MOVB R0,@C_V598(R7)
       MOV  *R10+,R11
* loc_121: draw a body
LOC121 DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB29,>6002
       MOV  *R10+,R11
* loc_122
LOC122 DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB30,>6002
       LI   R5,>0A
       BL   @FARCAL
       DATA PUTGFX,>6002
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC575: an officer was shot
*---------------------------------------------------------------
LOC575 CLR  R0
       MOVB @C_V59B(R5),R0
       CI   R0,>0300
       JHE  L575X
       DECT R10
       MOV  R11,*R10
       BL   @DEADGY
       MOV  *R10+,R11
       LI   R0,>0400
       MOVB R0,@C_V59B(R5)
       JMP  LOC595
L575X  RT

* loc_595: redraw the officer's desk
LOC595 DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       BL   @FARCAL
       DATA SUB28,>6002
       MOV  *R10+,R5
       CLR  R0
       MOVB @C_V59B(R5),R0
       CI   R0,>0100
       JNE  L595X
       CLR  R0
       MOVB R0,@C_V59B(R5)
L595X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC156: a closet was shot
*---------------------------------------------------------------
LOC156 MOVB @C_V598(R5),R0
       AI   R0,>0100
       MOVB R0,@WS+3
       CB   R0,@C_V4E5
       JNE  L156X
       DECT R10
       MOV  R11,*R10
       MOVB @C_V599(R5),@WS+9
       CLR  R8
       MOVB @WS+9,R8           R8 = dl
       CI   R8,>0400
       JEQ  L156K
       CI   R8,>0F00
       JNE  L156A
L156K  LI   R0,31*256          the powder kegs or the bomb
       MOVB R0,@C_V18D1
       BL   @BLAST
       BL   @FARCAL
       DATA CLS,>6002
       LI   R4,>0C02
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>5C             (TI: word-wrapped for 32 columns)
       BL   @FARCAL
       DATA TIMSGC,>6004
       JMP  LOC634
L156A  MOVB @C_V59B(R5),R0
       JNE  L156B
       CI   R8,>0A00
       JNE  L156B
       BL   @FARCAL            the alarm controls
       DATA GETRND,>6000
       MOVB @WS+3,R0
       CI   R0,>AF00
       JHE  L156C
       LI   R0,175*256
       MOVB R0,@C_V18D1
       LI   R0,>0100
       JMP  L156D
L156C  CLR  R0
       MOVB R0,@C_V18D1
L156D  MOVB R0,@WS+3
       MOVB R0,@C_V59D(R5)
       MOVB R0,@C_V4F3
       JMP  L156R
L156B  BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       CI   R0,>2400
       JHE  L156R
       MOV  *R10+,R11
       JMP  LOC170
L156R  MOV  *R10+,R11
L156X  RT

*---------------------------------------------------------------
* BLAST (blast): the bomb goes off
*---------------------------------------------------------------
BLAST  DECT R10
       MOV  R11,*R10
       LI   R2,10
BLLP   DECT R10
       MOV  R2,*R10
       BL   @FARCAL
       DATA CRASHS,>6004
       MOV  *R10,R2
       MOV  R2,R1
       BL   @FARCAL
       DATA SCRGRB,>6002
       MOV  *R10+,R2
       DEC  R2
       JNE  BLLP
       MOV  *R10+,R11
       RT

* BLASTQ (TI, Greg, Nov 2026): the blast's sound alone (SCRGRQ: no
* screen flash), for the win over the end picture
BLASTQ DECT R10
       MOV  R11,*R10
       LI   R2,10
BLQL   DECT R10
       MOV  R2,*R10
       BL   @FARCAL
       DATA CRASHS,>6004
       MOV  *R10,R2
       MOV  R2,R1
       BL   @FARCAL
       DATA SCRGRQ,>6002
       MOV  *R10+,R2
       DEC  R2
       JNE  BLQL
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC634: pause 50 ticks (about 2.7 s), then back to the title
* (START, as start_game does)
*---------------------------------------------------------------
LOC634 LI   R2,50
L634A  BL   @TTICK
       DEC  R2
       JNE  L634A
       B    @START

*---------------------------------------------------------------
* LOC170 / OPENCL (open_closet)
*---------------------------------------------------------------
LOC170 CLR  R0
       MOVB R0,@C_V59B(R5)
OPENCL DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB @C_V599(R5),R0
       CI   R0,>0E00
       JEQ  OC1
       CI   R0,>0A00
       JEQ  OC1
       MOVB @C_V59A(R5),R0
       JNE  OC1
       MOVB R0,@C_V599(R5)
OC1    LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       BL   @FARCAL
       DATA PRTCLC,>6002
       CLR  R0
       MOVB @C_V599(R5),R0
       MOVB R0,@WS+3
       JEQ  OCDONE
       CI   R0,>0A00
       JEQ  OCDONE
       CI   R0,>0E00
       JEQ  OC189
       LI   R2,7               " (U to Use)"
       JMP  OCMSG
OC189  MOVB @C_V4EB,@WS+3      a secret passage
       MOVB @C_V5A1(R5),@BL
       CLR  R0
       MOVB @WS+3,R0
       CLR  R7
       MOVB @BL,R7
       CI   R0,>0100
       JNE  OC2
       CI   R7,>1900
       JL   OCDONE
       LI   R2,8               " downstairs !"
       JMP  OCMSG
OC2    CI   R0,>0200
       JNE  OC3
       CI   R7,>1900
       JL   OCUP
       CI   R7,>3100
       JHE  OCUP
       JMP  OCDONE
OC3    CI   R7,>3100
       JHE  OCDONE
OCUP   LI   R2,9               " upstairs !"
OCMSG  BL   @FARCAL
       DATA PRTMSG,>6004
OCDONE BL   @FARCAL
       DATA LOC124,>6002
       BL   @FARCAL
       DATA LOC193,>6002
       MOV  *R10+,R11
       RT
