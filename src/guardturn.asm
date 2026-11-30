*****************************************************************
* The guard's turn (bcw-rust: guards.rs some_proc and its parts)
* SI (R5) = the guard's slot
*****************************************************************

* incb V5A1+si
INC5A1 MOVB @C_V5A1(R5),R0
       AI   R0,>100
       MOVB R0,@C_V5A1(R5)
       RT

*---------------------------------------------------------------
* SOMEPR (some_proc): one turn of a guard (type 10h)
*---------------------------------------------------------------
SOMEPR DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB135,>6002
       MOVB @C_V5A3(R5),R0
       JEQ  SP1
       BL   @SUB124
       BL   @LOC471
       JMP  SPX
SP1    BL   @INC5A1
       ANDI R0,>0100
       JNE  SP459
       BL   @LOC472
       JMP  SPX
SP459  BL   @FARCAL            look around
       DATA SUB115,>6002
       BL   @FARCAL
       DATA SUB119,>6002
       MOVB @C_V3802,R0
       MOVB R0,@WS+3
       JEQ  SP460
       BL   @FARCAL
       DATA XLATD,>6002
       CB   @WS+3,@C_V599(R5)
       JNE  SP461
SP460  BL   @FARCAL
       DATA SUB111,>6002
       MOVB @FZF,R0
       JNE  SP461
       BL   @FARCAL
       DATA SUB119,>6002
       MOVB @FCF,R0
       JEQ  SP462
       BL   @LOC466
       JMP  SPX
SP462  BL   @LOC462
       JMP  SPX
SP461  MOV  R6,R1              AX = DI
       MOVB @WS+13,@C_V5A6(R5)
       MOVB @C_V59D(R5),R0
       ANDI R0,>FD00
       MOVB R0,@C_V59D(R5)
       BL   @LOC477
SPX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOC462: an alerted guard looks for the player in all 4 ways
*---------------------------------------------------------------
LOC462 DECT R10
       MOV  R11,*R10
       MOVB @C_V4F3,R0
       JNE  L465J
       MOVB @C_V59D(R5),R0
       ANDI R0,>0300
       CI   R0,>0100
       JNE  L465J
       CLR  R0
       MOVB R0,@C_V3806
       LI   R0,>1100
       MOVB R0,@C_V381B
       MOVB R0,@WS+3
L464   MOVB @WS+3,R0
       ANDI R0,>0F00
       MOVB R0,@WS+3
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA COLDET,>6002
       MOVB @C_V3806,R0
       MOVB R0,@WS+3
       JEQ  L463
       AI   R0,->800
       MOVB R0,@C_V59B+1(R5)
       MOVB @C_V598(R5),@C_V59B(R5)
       MOVB @C_V3807,R0
       MOVB R0,@WS+3
       MOVB R0,@C_V599(R5)
       MOVB @C_V59D(R5),R0
       ORI  R0,>0200
       MOVB R0,@C_V59D(R5)
       MOV  *R10+,R11
       JMP  LOC466
L463   CLR  R0
       MOVB @C_V381B,R0
       MOV  R0,R7
       SLA  R0,1
       MOVB R0,@C_V381B
       ANDI R7,>8000
       JNE  L465J
       MOVB R0,@WS+3
       JMP  L464
L465J  MOV  *R10+,R11
LOC465 MOVB @C_V598(R5),R0
       MOVB R0,@WS+3
       CB   R0,@C_V59B+1(R5)
       JEQ  LOC467
       CB   R0,@C_V59B(R5)
       JEQ  LOC467
LOC466 DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB127,>6002
       MOVB @FCF,R0
       JEQ  L466A
       BL   @FARCAL
       DATA SUB118,>6002
       MOVB @FCF,R0
       JEQ  L466A
       MOVB @C_V59D(R5),R0
       ANDI R0,>FD00
       MOVB R0,@C_V59D(R5)
       MOV  *R10+,R11
       JMP  LOC467
L466A  MOV  *R10+,R11
       JMP  LOC471

*---------------------------------------------------------------
* LOC467: the guard turns, maybe shoots
*---------------------------------------------------------------
LOC467 DECT R10
       MOV  R11,*R10
       MOVB @C_V59D(R5),R0
       MOV  R0,R7
       ANDI R7,>0100
       JNE  L467A
       CLR  R0                 loc_470
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB129,>6002
       JMP  L467X
L467A  ANDI R0,>0200
       JEQ  L468
       BL   @FARCAL
       DATA SUB120,>6002
L468   LI   R0,>FF00
       MOVB R0,@WS+3
       DECT R10
       MOV  R5,*R10            the guard
       BL   @FARCAL
       DATA SUB129,>6002
       BL   @FARCAL
       DATA SUB111,>6002
       CLR  R0
       MOVB @FZF,R0
       DECT R10
       MOV  R0,*R10            zf
       MOV  R6,R3              CX = DI
       MOV  R0,R0
       JNE  L468B
       SB   @WS+7,@WS+7        CL = 0
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @FSF,R0
       JEQ  L468B
       MOV  @2(R10),R7
       MOVB @C_V599(R7),@WS+7
L468B  MOV  *R10+,R8           zf
       MOV  *R10+,R7           the guard
       MOVB @WS+7,R0
       MOVB R0,@C_V5A6(R7)
       MOVB R0,@C_V59A(R7)
       MOV  R8,R8
       JEQ  L467X
       BL   @SHOTG
L467X  MOV  *R10+,R11
       JMP  LOC471

*---------------------------------------------------------------
* LOC471: draw the guard standing in its cell
*---------------------------------------------------------------
LOC471 DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       CLR  R2
       MOVB @C_V599(R5),@BL
       CLR  R0
       MOVB @C_V6AF(R2),R0
       SLA  R0,2
       MOVB R0,@WS+3
       MOVB @WS+9,R7
       AB   R0,R7
       MOVB R7,@WS+9
       SLA  R2,1
       MOVB @C_V6C7+1(R2),R0
       MOVB @C_V6C7(R2),@WS+1
       A    R0,R6
       SRL  R2,1
       MOVB @C_V716(R2),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V10AB
       MOV  *R10+,R11
       JMP  LOC452

*---------------------------------------------------------------
* LOC451: the guard is in cell BX: claim it, then draw
*---------------------------------------------------------------
LOC451 ANDI R2,>00FF
       MOV  R5,R1              AX = SI
       MOVB @WS+11,@C_V54F(R2)
       MOVB @WS+11,@C_V557(R2)
       MOVB @C_V599(R5),@BL
       MOVB @C_V70B(R2),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V10AB
*---------------------------------------------------------------
* LOC452: build the guard's picture and draw it
*---------------------------------------------------------------
LOC452 DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       DECT R10                TI: the guard is drawn (GVIS, BLDSPR)
       MOV  R2,*R10
       MOV  R5,R2
       AI   R2,->80
       CI   R2,>80
       JHE  L452G
       SRL  R2,3
       SETO @GVIS(R2)
       SETO @SIG               (the sprites are built again)
L452G  MOV  *R10+,R2
       INCT R4
       AI   R6,>140
       MOVB @WS+9,@C_XPOS
       MOVB R4,@C_XPOS+1
       MOVB @C_V599(R5),@BL
       CLR  R0
       MOVB @BL,R0
       LI   R7,>7700
       CI   R0,>0200
       JNE  L452A
       LI   R7,>7500
L452A  MOVB R7,@C_V10A7
       ANDI R2,>00FF
       MOVB @C_V44E9(R2),R0
       CB   @C_ROOM_INDEX,@H3C
       JNE  L452B
       CI   R5,>80
       JNE  L452B
       SB   @BL,@BL            the Fuehrer himself
       LI   R0,>4B00
L452B  MOVB R0,@C_V10A3
       ANDI R2,>00FF
       CB   @C_ROOM_INDEX,@H3C
       JEQ  L452C
       MOVB @C_V59A(R5),@BL
L452C  MOVB @C_V6DF(R2),R0     al
       LI   R7,>2000           ah
       MOVB @C_V3808,R8
       JEQ  L452D
       AI   R8,->100
       MOVB R8,@C_V3808
       MOV  R7,R0
       LI   R7,>6400
       MOVB R0,@C_V10A4
L452D  MOVB R7,@C_V10A2
       MOVB R0,@C_V10A6
       MOVB @C_V6EA(R2),@C_V10A8
       MOV  R6,R1              AX = DI*2 + DX
       SLA  R1,1
       A    R4,R1
       MOVB @WS+3,@C_V5A4(R5)
       MOVB R1,@C_V5A4+1(R5)
       MOVB @C_V599(R5),R0
       JEQ  L452E
       DECT R10                (AX kept)
       MOV  R1,*R10
       CLR  R1                 TI: more than 2 guards in the room: their
       LI   R7,C_V597+>80      steps are silent, only the player's sound
GFS1   MOVB *R7,R0             (Greg, Nov 2026: they covered the game's
       ANDI R0,>F000           other sounds)
       CI   R0,>1000
       JNE  GFS2
       INC  R1
GFS2   AI   R7,16
       CI   R7,C_V597+>100
       JNE  GFS1
       MOV  R1,R0
       MOV  *R10+,R1
       CI   R0,2
       JGT  L452E
       LI   R0,>0200
       MOVB R0,@C_SPEAKER_DELAY
       CLR  R0
       MOVB R0,@C_CLICK_SOUND
       LI   R0,>0400
       MOVB R0,@C_CLICK_SOUND+1
       BL   @FARCAL
       DATA FOOTST,>6004
L452E  LI   R5,>1E
       BL   @FARCAL
       DATA PUTGFX,>6002
       MOV  *R10+,R5
       MOV  *R10+,R11
       RT
H3C    BYTE >3C
       EVEN

*---------------------------------------------------------------
* LOC472: the guard walks
*---------------------------------------------------------------
LOC472 DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB127,>6002
       MOVB @FCF,R0
       JEQ  L475
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>FF00
       JNE  L473
       MOVB @C_V59D(R5),R0
       MOVB R0,@WS+3
       JLT  L474
       MOV  R0,R7
       SRL  R0,1
       MOVB R0,@WS+3
       ANDI R7,>0100
       JNE  L472C
       MOV  *R10+,R11
       JMP  LOC477
L472C  B    @CAUGHT
L473   BL   @FARCAL
       DATA SUB118,>6002
       MOVB @FCF,R0
       JEQ  L475
L474   BL   @FARCAL
       DATA SUB114,>6002
       JMP  L476
L475   CLR  R7                 step forward into cell BX
       MOVB @C_V598(R5),@WS+15
       CLR  R0
       MOVB R0,@C_V54F(R7)
       MOVB R0,@C_V557(R7)
       MOVB @BL,@C_V598(R5)
L476   MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       MOV  *R10+,R11
       B    @LOC451

*---------------------------------------------------------------
* LOC477: the guard reacts to the player
*---------------------------------------------------------------
LOC477 DECT R10
       MOV  R11,*R10
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  L479
       MOVB @C_V4F8,R0
       JNE  L478
       MOVB @C_DOOR_OPEN_ATTEMPTS,R0
       JNE  L478
       MOVB @C_GUN_DIR,R0
       MOVB R0,@WS+3
       JNE  L477B
       MOVB @C_V59D(R5),R0     loc_483: your gun is away
       JLT  L477R
       CLR  R0                 loc_484: the guard asks for a pass
       MOVB R0,@C_V599(R5)
       MOVB R0,@C_V381E
       MOVB R0,@C_V380C
       MOVB R0,@C_V381D
       LI   R0,>8000
       MOVB R0,@C_V5A3(R5)
       MOVB @C_V598(R5),@C_V59B+1(R5)
       BL   @FARCAL
       DATA SUB153,>6002
       BL   @FARCAL
       DATA SUB141,>6002
       LI   R0,>0100
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA SUB130,>6002
       MOV  *R10+,R11
       B    @LOC471
L477R  MOV  *R10+,R11
       B    @LOC465
L477B  MOVB @C_V4D9,R0
       JNE  L478
       BL   @FARCAL
       DATA XLATD,>6002
       CB   @WS+3,@C_V5A6(R5)
       JEQ  L478
       MOVB @C_V59D(R5),R0
       JGT  L478
       JEQ  L478
       MOV  *R10+,R11
       B    @LOC466
L478   BL   @FARCAL
       DATA SUB153,>6002
       BL   @FARCAL
       DATA SUB141,>6002
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA SUB104,>6002
L479   MOVB @C_V59E(R5),R0
       JNE  L480
       MOVB R0,@C_V59A(R5)
       JMP  L477X
L480   MOVB @C_V3803,R0
       AB   @C_V4E5,R0
       MOVB R0,@C_V59B+1(R5)
       MOVB @C_V5A6(R5),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V599(R5)
       CB   R0,@C_V59A(R5)
       JNE  L480B
       BL   @SHOTG
       JMP  L477X
L480B  MOVB R0,@C_V59A(R5)
L477X  MOV  *R10+,R11
       B    @LOC466

*---------------------------------------------------------------
* SHOTG (shooting_guard): the guard fires
*---------------------------------------------------------------
SHOTG  DECT R10
       MOV  R11,*R10
       MOVB @C_V59E(R5),R0
       JNE  SG1
       MOVB R0,@C_V59A(R5)     out of bullets
       LI   R0,>1D00
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SPKHI,>6004
       BL   @FARCAL
       DATA SUB153,>6002
       BL   @FARCAL
       DATA SUB141,>6002
       DECT R10
       MOV  R5,*R10
       LI   R5,>80
SGL    CLR  R0
       MOVB @C_V597(R5),R0
       MOVB R0,@WS+3
       CI   R0,>1000
       JNE  SGN
       BL   @FARCAL
       DATA SUB153,>6002
       BL   @FARCAL
       DATA SUB141,>6002
       LI   R0,>0100
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       MOV  *R10+,R5
       B    @SGX
SGN    AI   R5,>10
       CI   R5,>100
       JNE  SGL
       MOV  *R10+,R5
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       JMP  SGX
SG1    AI   R0,->100
       MOVB R0,@C_V59E(R5)
       CLR  R2
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       CLR  R2
       MOVB @C_V59A(R5),@BL
       MOVB @WS+9,R0
       AB   @C_V8B6(R2),R0
       MOVB R0,@WS+9
       SLA  R2,1
       MOVB @C_V8C2+1(R2),R0
       MOVB @C_V8C2(R2),@WS+1
       A    R0,R6
       BL   @MODSPR
       DECT R10
       MOV  R6,*R10
       DECT R10
       MOV  R4,*R10
       LI   R0,>7100
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       MOV  *R10+,R4
       MOV  *R10+,R6
       MOVB @C_V59A(R5),R0     its gun direction,
       MOVB @C_V598(R5),@WS+1  the shooter: guard SI
       BL   @FARCAL            TI: the flash for one tick
       DATA FLSHON,>6000
       BL   @FARCAL
       DATA GUNSND,>6004
       BL   @TTICK
       LI   R0,>1B00
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       BL   @FARCAL
       DATA FLSHOF,>6000
       MOVB @C_V59A(R5),@WS+3
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA COLDET,>6002
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>4000
       JNE  SGX
       BL   @FARCAL            in the line of fire
       DATA GETRND,>6000
       MOVB @WS+3,R0
       AI   R0,>1000
       MOVB R0,@WS+3
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       CB   R0,@C_V439E(R2)
       JHE  SGX
       BL   @FARCAL
       DATA ADJHLT,>6002
       MOVB @FCF,R0
       JEQ  SGX
       JMP  CAPTRD
SGX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* CAPTRD (captured) and CAUGHT: "They got you !"
*---------------------------------------------------------------
CAPTRD LI   R0,>0400
       MOVB R0,@C_CAP_COUNTER
CPL    BL   @FARCAL
       DATA SCRGRB,>6002
       BL   @FARCAL
       DATA SCRGRB,>6002
       LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SPKLO,>6004
       LI   R0,>FF00
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SPKLO,>6004
       MOVB @C_CAP_COUNTER,R0
       AI   R0,->100
       MOVB R0,@C_CAP_COUNTER
       JNE  CPL
CAUGHT BL   @FARCAL
       DATA CLS,>6002
       LI   R4,>0C0E
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>5D
       BL   @FARCAL
       DATA PRTMSG,>6004
       B    @LOC634

*---------------------------------------------------------------
* SUB124: a guard who has stopped the player
*---------------------------------------------------------------
SUB124 DECT R10
       MOV  R11,*R10
       MOVB @C_V5A3(R5),R0
       JLT  S510
       JMP  S516
S510   BL   @FARCAL
       DATA SUB115,>6002
       MOVB @FCF,R0
       JNE  S511
       MOVB @C_V598(R5),@BL
       CLR  R1
       MOVB @C_V3802,@WS+3
       MOV  R1,R6
       BL   @FARCAL
       DATA SUB123,>6002
       MOVB @FCF,R0
       JNE  S511
       MOVB @C_V3802,@C_V5A6(R5)
       LI   R0,>0100
       MOVB R0,@C_V5A3(R5)
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       MOVB @C_V385C(R2),@C_V5A2(R5)
       SETO R0
       MOVB R0,@C_V4C6
       CLR  R0
       MOVB R0,@C_V380B
       MOVB @WS+11,@C_V3809
       MOVB R5,@C_V3809+1
       LI   R0,>0400
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @INC5A1
       B    @S124X
S511   MOVB @C_GUN_DIR,R0
       JNE  S513
       MOVB @C_V381D,R0
       JNE  S511B
       AI   R0,>100
       MOVB R0,@C_V381D
       LI   R0,>0300
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA SUB126,>6002
       CLR  R2
       MOVB @C_SKILL_LEVEL,@BL
       MOVB @WS+3,R0
       AB   @C_V3857(R2),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V5A2(R5)
S511B  MOVB @C_V5A2(R5),R0
       AI   R0,->100
       MOVB R0,@C_V5A2(R5)
       JEQ  S513
       BL   @INC5A1
       JMP  S124X
S513   BL   @FARCAL
       DATA LOC513,>6002
       JMP  S124X
S516   BL   @FARCAL
       DATA SUB115,>6002
       MOVB @FCF,R0
       JNE  S513
       MOVB @C_GUN_DIR,R0
       JNE  S513
       MOVB @C_V381E,R0
       JNE  S517
       MOVB @C_V5A2(R5),R0
       AI   R0,->100
       MOVB R0,@C_V5A2(R5)
       JEQ  S518
       BL   @INC5A1
       JMP  S124X
S518   BL   @FARCAL
       DATA LOC518,>6002
       JMP  S124X
S517   CLR  R2                 loc_517: you showed a pass
       MOVB @C_V4EB,@BL
       DEC  R2
       MOVB @C_V381E,R0
       MOVB @C_KEYZ(R2),R7
       INV  R7
       SZCB R7,R0
       MOVB R0,@WS+3
       JEQ  S517B
       LI   R0,>0200           loc_514: the right pass
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       LI   R0,>8000
       MOVB R0,@C_V59D(R5)
       CLR  R0
       MOVB R0,@C_V5A3(R5)
       MOVB R0,@C_V4C6
       MOVB R0,@C_V59A(R5)
       LI   R0,>0100
       MOVB R0,@C_V3808
       CLR  R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB129,>6002
       BL   @INC5A1
       JMP  S124X
S517B  CLR  R7                 the wrong pass: the guard keeps it
       MOVB @C_V381E,R7
       MOVB @C_V5A0(R5),R0
       SOCB R7,R0
       MOVB R0,@C_V5A0(R5)
       CLR  R0
       MOVB @C_PASSES,R0
       XOR  R7,R0
       MOVB R0,@C_PASSES
       CLR  R0
       MOVB R0,@C_V381E
       MOVB R0,@WS+3
       DECT R10
       MOV  R5,*R10
       BL   @FARCAL
       DATA PRTPAS,>6002
       MOV  *R10+,R5
       BL   @FARCAL
       DATA LOC518,>6002
S124X  MOV  *R10+,R11
       RT
