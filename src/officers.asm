*****************************************************************
* The officers, new guards coming in, the per-turn object update
* (bcw-rust: guards.rs v455a, sub_105/106; items.rs v1e88,
* some_proc2)
*****************************************************************

HEILT  EQU  >B3FE              TCOUNT at the last Heil (V455A)
H02B   BYTE >02
H40B   BYTE >40
HFFC   BYTE >FF
HF8B   BYTE >F8
       EVEN

*---------------------------------------------------------------
* V455A: one turn of an officer (type 50h)
*---------------------------------------------------------------
V455A  DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB @C_V59B(R5),R0
       MOVB R0,@WS+3
       CI   R0,>0300
       JL   L583
       CI   R0,>0500
       JHE  L577
       B    @TV45X
L577   MOVB @C_V4F3,R7         loc_577
       JNE  L577A
       MOVB @C_V59D(R5),R7
       ANDI R7,>0100
       JEQ  L577A
       BL   @FARCAL
       DATA SUB120,>6002
L577A  MOVB @C_V3850,R0
       SOCB @C_V3850+1,R0
       JNE  L577B
       LI   R0,>0500
       MOVB R0,@C_V59B(R5)
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       CI   R0,>C400
       JL   TL595
       LI   R0,>0200
       MOVB R0,@C_V3850
       CLR  R0
       MOVB R0,@C_V3850+1
       LI   R0,>0100
       MOVB R0,@C_V3808
       JMP  TL595
L577B  MOV  @TCOUNT,R0         TI: each Heil waits at least 3 s (55 PC
       S    @HEILT,R0          ticks) after the one before; the PC's
       CI   R0,55              generals in room 3Ch said one about every
       JL   TL595              second (Greg, Nov 2026)
       MOV  @TCOUNT,@HEILT
       MOVB @C_V3850+1,R0
       MOVB @C_V3850,@WS+1
       DEC  R0
       MOVB @WS+1,@C_V3850
       MOVB R0,@C_V3850+1
       MOV  R0,R0
       JEQ  L577N
       LI   R7,>8200
       JMP  L577Q
L577N  MOVB @C_V59B(R5),R7
       AI   R7,>100
       MOVB R7,@C_V59B(R5)
       LI   R7,>8700
L577Q  MOVB R7,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       LI   R0,>0200
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       JMP  TL595
L583   MOVB @C_V5A3(R5),R0
       JEQ  L586
       MOVB @C_V59B(R5),R0
       DECT R10
       MOV  R0,*R10
       BL   @FARCAL
       DATA SUB124,>6006
       MOV  *R10+,R0
       MOVB R0,@C_V59B(R5)
       MOVB R0,@WS+3
       SETO R7
       MOVB R7,@C_V599(R5)
       MOVB @C_V59D(R5),R7
       ANDI R7,>0100
       JNE  TL590
       MOVB @C_V3808,R7
       JEQ  TL595
       LI   R7,>0100
       MOVB R7,@C_V59B(R5)
       CLR  R7
       MOVB R7,@C_V3808
       MOVB @C_V380B,R7
       JEQ  TL595
       BL   @PSECM
       JMP  TL595
* far jumps to the endings below
TL595  B    @L595T
TL590  B    @L590T
TL593  B    @L593T
TV45X  B    @V45X
L586   CLR  R0
       MOVB R0,@C_V3804
       MOVB R0,@C_V3855
       MOVB R0,@C_V3855+1
L587   MOVB @C_V3855+1,R2
       MOVB @C_V3855,@BL
       MOV  R2,R7
       INC  R7
       MOVB @WS+15,@C_V3855
       MOVB R7,@C_V3855+1
       MOVB @C_V448B(R2),R0
       MOVB R0,@WS+3
       JNE  L587A
       CB   @C_V59B(R5),@H02B  loc_592
       JEQ  L593T
       MOVB @C_V3804,R0
       JNE  L590T
       JMP  L595T
L587A  MOVB R0,@C_V3854
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA SUB122,>6002
       CB   @WS+3,@H40B
       JNE  L587
       MOVB @C_GUN_DIR,R0
       MOVB R0,@WS+3
       JEQ  L589
       MOVB @C_V4D9,R0
       JNE  L593T
       BL   @FARCAL
       DATA XLATD,>6002
       CB   @WS+3,@C_V3854
       JNE  L589
       CB   @C_V59B(R5),@H02B
       JEQ  L595T
       LI   R0,>0100
       MOVB R0,@C_V59D(R5)
       LI   R0,>0200
       MOVB R0,@C_V59B(R5)
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA SUB104,>6002
       JMP  L595T
L589   CB   @C_V59B(R5),@H02B
       JEQ  L593T
       MOVB @C_V59D(R5),R0
       ANDI R0,>0100
       JNE  L590T
       MOVB @C_V3804,R0
       JNE  L590T
       MOVB @C_V59D(R5),R0     loc_594
       JLT  L595T
       CLR  R0
       MOVB R0,@C_V381E
       MOVB R0,@C_V380C
       MOVB R0,@C_V381D
       LI   R0,>8000
       MOVB R0,@C_V5A3(R5)
       LI   R0,>0100
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA SUB130,>6002
       LI   R0,>0100
       MOVB R0,@C_V59B(R5)
L595T  BL   @FARCAL
       DATA LOC595,>6006
       JMP  V45X
L590T  BL   @LOC590
       JMP  V45X
L593T  BL   @LOC593
V45X   MOV  *R10+,R11
       RT

* loc_593 / loc_590 / loc_573: the officer calls for help
LOC593 CLR  R0
       MOVB R0,@C_V59B(R5)
LOC590 DECT R10
       MOV  R11,*R10
       MOVB @C_V4F3,R0
       JNE  L573
       BL   @FARCAL
       DATA SUB104,>6002
       BL   @FARCAL
       DATA SUB120,>6002
L573   CLR  R0
       MOVB @C_SKILL_LEVEL,R0
       CI   R0,>0300
       JL   L573X
       MOVB @WS+11,@C_V3852
       MOVB R5,@C_V3852+1
       SETO R0
       MOVB R0,@C_V384F
       BL   @SUB105
       MOVB @C_V3852+1,R5
       MOVB @C_V3852,@WS+11
       MOVB @FCF,R0
       JNE  L573X
       LI   R0,>0300
       MOVB R0,@C_V59B(R5)
L573X  BL   @FARCAL
       DATA LOC595,>6006
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB105 / SUB106: bring a new guard into the room (CF set = none)
*---------------------------------------------------------------
SUB105 DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       BL   @SUB106
       MOV  *R10+,R5
       MOV  *R10+,R11
       RT
SUB106 DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB R0,@C_V384B
       MOVB R0,@C_V384B+1
       MOVB R0,@C_V384D
       MOVB R0,@C_V384D+1
       LI   R7,>80
       CLR  R8
S106L  MOVB @C_V597(R7),R0
       MOVB R0,@WS+3
       JNE  S106A
       MOV  R7,R8              a free slot
       JMP  S106F
S106A  CB   R0,@H40B
       JNE  S106N
       MOVB @C_V384B,R0        a body
       SOCB @C_V384B+1,R0
       JNE  S106B
       MOVB @WS+15,@C_V384B
       MOVB R7,@C_V384B+1
S106B  MOVB @C_V59A(R7),R0
       MOVB R0,@WS+3
       JEQ  S106N
       CB   R0,@HFFC
       JEQ  S106N
       CLR  R2
       MOVB R0,@BL
       CB   @C_V597(R2),@H40B
       JNE  S106N
       MOVB @WS+15,@C_V384B
       MOVB R7,@C_V384B+1
       MOVB @WS+15,@C_V384D
       MOVB R7,@C_V384D+1
S106N  AI   R7,>10
       CI   R7,>100
       JNE  S106L
       MOVB @C_V384B+1,R2      loc_429: replace a body
       MOVB @C_V384B,@BL
       MOV  R2,R2
       JNE  S106C
       MOV  R7,R5
       B    @L432T
S106C  MOVB @C_V384D,R0
       SOCB @C_V384D+1,R0
       JNE  S106D
       CLR  R1
       MOVB @C_V598(R2),@WS+3
       MOV  R1,R6
       CLR  R0
       MOVB R0,@C_V54F(R6)
S106D  MOV  R2,R8
S106F  MOV  R8,R5
       BL   @FARCAL            loc_431
       DATA SUB108,>6002
       MOVB @BL,R0
       JGT  S106G
       JEQ  S106G
       JMP  L432T
S106G  EQU  $
       BL   @FARCAL
       DATA SUB107,>6002
       MOVB @FCF,R0
       JEQ  S433
       MOVB @BL,R0
       AB   @C_V3837,R0
       MOVB R0,@BL
       BL   @FARCAL
       DATA SUB107,>6002
       MOVB @FCF,R0
       JNE  L432T
S433   CLR  R7                 loc_433: the new guard
S433L  MOVB @C_V383B(R7),R0
       MOV  R5,R8
       A    R7,R8
       MOVB R0,@C_V597(R8)
       INC  R7
       CI   R7,>10
       JNE  S433L
       LI   R6,>10
       MOVB @BL,@C_V598(R5)
       MOVB @BL,@C_V59B(R5)
       SETO R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB129,>6002
       MOVB @C_V599(R5),@C_V59A(R5)
       BL   @FARCAL
       DATA SUB111,>6002
       MOVB @FZF,R0
       JEQ  S435
       MOV  R6,R1
       MOVB @WS+13,@C_V5A6(R5)
       MOVB @WS+13,@C_V59A(R5)
S435   CLR  R2
       MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       BL   @FARCAL
       DATA LOC451,>6006
       LI   R0,>0500
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA QUEUE,>6002
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       ANDI R0,>0F00
       AI   R0,>2800
       MOVB @C_START_KEY,R7
       JEQ  S435A
       AI   R0,>1400
S435A  MOVB R0,@WS+3
       MOVB R0,@C_V503
       BL   @FARCAL
       DATA CLRCF,>6002
       JMP  S106X
L432T  BL   @FARCAL
       DATA LOC432,>6002
S106X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* PSECM (print_secret_message): what a bribed officer tells you
*---------------------------------------------------------------
PSECM  DECT R10
       MOV  R11,*R10
       LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       BL   @FARCAL
       DATA GETRND,>6000
       CLR  R0
       MOVB @WS+3,R0
       ANDI R0,>0700
       SRL  R0,7
       MOV  R0,R1
       MOV  R0,R6
       MOV  R0,R7
       MOVB @C_V46DA+1(R7),R0
       MOVB @C_V46DA(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
       MOV  *R10+,R11
       RT

* V46EA: "PASS n" for this floor
V46EA  DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V4EB,@BL
       DEC  R2
       CLR  R7
       MOVB @C_KEYZ(R2),@WS+15
       CLR  R2
V46L   INC  R2
       SRL  R7,1
       JNC  V46L
       MOVB @WS+15,@WS+3
       MOV  R2,R4
       LI   R2,>56
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  *R10+,R11
       RT

* LOC598: three digits of a combination
LOC598 DECT R10
       MOV  R11,*R10
L598R  BL   @FARCAL
       DATA GETRND,>6000
       CLR  R0
       MOVB @WS+3,R0
       ANDI R0,>0700
       JEQ  L598R
       SWPB R0
       MOV  R0,R1
       MOV  R0,R8
       LI   R9,3
L598L  DECT R10
       MOV  R8,*R10
       DECT R10
       MOV  R9,*R10
       CLR  R4
       MOVB @C_V4C7(R8),@WS+9
       ANDI R4,>000F
       CI   R4,>0A
       JL   L598A
       ANDI R4,7
L598A  LI   R2,>21
       BL   @FARCAL
       DATA PRTMSG,>6004
       MOV  *R10+,R9
       MOV  *R10+,R8
       INC  R8
       DEC  R9
       JNE  L598L
       MOV  R8,R2
       CLR  R3
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* V1E88: a body, each turn (it may be dragged)
*---------------------------------------------------------------
V1E88  MOVB @C_V59A(R5),R0
       MOVB R0,@WS+3
       JEQ  V1EX
       CB   R0,@HFFC
       JNE  V1ES
       MOVB @C_V4E5,R0
       SB   @WS+5,R0
       MOVB R0,@WS+3
       JEQ  V1EX
       CB   R0,@HF8B
       JEQ  V1EX
       JMP  LOC228
V1ES   MOV  R1,R6              somewhereElse
       MOVB @C_V54F(R2),R0
       MOVB R0,@WS+3
       JEQ  LOC228
       C    R1,R5
       JEQ  LOC228
       DECT R10
       MOV  R11,*R10
       CB   @C_V597(R6),@H40B
       JEQ  V1E2
       BL   @FARCAL
       DATA LOC196,>6006
       JMP  V1E3
V1E2   BL   @FARCAL
       DATA LOC122,>6006
V1E3   MOV  *R10+,R11
V1EX   RT
LOC228 CLR  R0
       MOVB R0,@C_V59A(R5)
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA LOC121,>6006
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SPROC2 (some_proc2): a closet, each turn (shuts when you leave)
*---------------------------------------------------------------
SPROC2 MOVB @C_V59B(R5),R0
       JNE  SP2X
       INC  R2
       CB   @WS+5,@C_V4E5
       JEQ  SP2X
       DEC  R2
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA V1ED2,>6006
       MOV  *R10+,R11
SP2X   RT
