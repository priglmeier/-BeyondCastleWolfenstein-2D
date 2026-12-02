*****************************************************************
* Leaving a room and entering the next one
* (bcw-rust: main_loop.rs loc_299, loc_305-loc_312; core.rs
* end_of_game)
*****************************************************************

*---------------------------------------------------------------
* LOC299: out through the room's exit door (to the next floor)
*---------------------------------------------------------------
LOC299 LI   R0,>0100
       MOVB R0,@C_V2ED2
       MOVB @C_V4E5,R0
       SB   @C_V4D5,R0
       MOVB R0,@C_V2ED3
       JEQ  L299A
       SETO R0
       MOVB R0,@C_V2ED2
L299A  MOVB @C_ROOM_INDEX,@C_V2ED1
       DECT R10
       MOV  R11,*R10
       BL   @ACTBR
       MOVB @C_V5E4,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       LI   R2,>3F             find the door in the new room
L299L  MOVB @C_V597(R2),R0
       ANDI R0,>1000
       JNE  L299F
       DEC  R2
       JLT  L299N
       JMP  L299L
L299N  LI   R2,>24
L299F  MOVB @WS+5,R0
       AB   @C_V2ED3,R0
       MOVB R0,@C_V4E5
       BL   @FARCAL
       DATA SUB75,>6002
       MOV  *R10+,R11
       JMP  LOC311

*---------------------------------------------------------------
* LOC305 / LOC308: off the left / right edge
*---------------------------------------------------------------
LOC305 DECT R10
       MOV  R11,*R10
       BL   @ACTBR
       MOVB @C_V5E0,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       CLR  R0
       MOVB R0,@C_V2ED2
       LI   R2,7
       LI   R0,2
       MOV  *R10+,R11
       JMP  LOC306
LOC308 DECT R10
       MOV  R11,*R10
       BL   @ACTBR
       MOVB @C_V5E1,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       CLR  R0
       MOVB R0,@C_V2ED2
       CLR  R2
       LI   R0,1
       MOV  *R10+,R11
* loc_306: R0 = the wall bit (ah); go down the column from BX to
* the first cell without it
LOC306 SWPB R0
       MOV  R0,R8
       INV  R8
L306L  MOVB @C_V597(R2),R0
       SZCB R8,R0
       JEQ  L306X
       AI   R2,8
       JMP  L306L
L306X  MOVB @WS+5,@C_V4E5
       JMP  LOC311

*---------------------------------------------------------------
* LOC309 / LOC310: off the top / bottom edge
*---------------------------------------------------------------
LOC309 DECT R10
       MOV  R11,*R10
       BL   @ACTBR
       MOVB @C_V4E5,@BL
       LI   R0,>0400
       MOVB R0,R1
       BL   @FARCAL
       DATA SUB77,>6002
       MOVB @C_V5E2,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       LI   R2,>40
       LI   R0,>0800
       MOVB R0,R1
       BL   @FARCAL
       DATA SUB78,>6002
       MOVB @C_V4E5,R0
       ORI  R0,>3800
       MOVB R0,@C_V4E5
       MOV  *R10+,R11
       JMP  LOC311
LOC310 DECT R10
       MOV  R11,*R10
       BL   @ACTBR
       MOVB @C_V4E5,R0
       AI   R0,>0800
       MOVB R0,@BL
       LI   R0,>0800
       MOVB R0,R1
       BL   @FARCAL
       DATA SUB77,>6002
       MOVB @C_V5E3,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       CLR  R2
       LI   R0,>0400
       MOVB R0,R1
       BL   @FARCAL
       DATA SUB78,>6002
       MOV  *R10+,R11

LOC311 CLR  R0
       MOVB @C_V4E5,@WS+1
*---------------------------------------------------------------
* LOC312: enter the new room; R0 = the player's cell (low byte)
*---------------------------------------------------------------
LOC312 DECT R10
       MOV  R11,*R10
       BL   @SNDOFF            TI: the last step's noise stops here (the
*                              room change serves no video frames, so
*                              it hissed on until the room was drawn,
*                              Nov 2026; the PC's step is a short click)
       SWPB R0
       MOVB R0,@C_V502
       CLR  R0
       MOVB R0,@C_MOVE_DIR
       MOVB R0,@C_V4EE
       MOVB R0,@C_V4EE+1
       MOVB R0,@C_V2ED3
       MOVB @C_ROOM_INDEX,R0
       CB   R0,@C_V4DC
       JNE  L314
       MOVB @C_V2ED4,R0
       JNE  L314
       LI   R2,>12             the room of the bomb: open it up
L313   CLR  R0
       MOVB R0,@C_V597(R2)
       INC  R2
       MOV  R2,R7
       ANDI R7,7
       CI   R7,7
       JL   L313
       INCT R2
       CI   R2,>25
       JL   L313
       MOV  R2,R3
       ANDI R3,7
       MOVB @C_V2ED4,R0
       AI   R0,>100
       MOVB R0,@C_V2ED4
L314   BL   @FARCAL
       DATA SUB79,>6002
       BL   @REFRSH
       CLR  R0
       MOVB R0,@C_ALARM_SOUNDING
       MOVB R0,@C_V18D1
       MOVB R0,@C_V4C6
       SETO R0
       MOVB R0,@C_V773
       MOVB @C_V4F3,R0
       JEQ  L314A
       ORI  R0,>8000
       MOVB R0,@C_V4F3
       BL   @FARCAL
       DATA SUB104,>6002
L314A  BL   @FARCAL
       DATA SUB76,>6002
       LI   R2,1               the floor: 1, 2 or 3
       CLR  R0
       MOVB @C_ROOM_INDEX,R0
       CI   R0,>1900
       JL   L314B
       INC  R2
       CI   R0,>3100
       JL   L314B
       INC  R2
L314B  MOVB @WS+5,@C_V4EB
       CI   R0,>0100
       JNE  L312X
       MOVB @C_V4DC,R0         back in room 1, the exit
       JNE  L314C
       MOVB @C_V4F5,R0
       JEQ  L312X
L314C  CB   R0,@H3C
       JNE  L314D
       MOVB R0,@C_RESUME_GAME
L314D  JMP  ENDGM
L312X  MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* ENDGM (end_of_game): the mission is over: the skill level goes up
* after a win, the telegram (reflowed for 32 columns, TIWRAP), then
* Return goes back to the title. After a win the PC's end picture
* shows first (PICON), unless a game is saved.
*---------------------------------------------------------------
ENDGM  CB   @C_RESUME_GAME,@H3C
       JNE  EG1
EGP    LI   R0,1               the PC's end picture, if no game is
       BL   @FARCAL            saved (Greg, Nov 2026): Return, or about
       DATA PICON,>6000        5.5 s
       DECT R10
       MOV  R0,*R10
       MOVB @C_V4DC,R0         TI: a win with the bomb not gone off yet:
       JNE  EGW                its sound with the picture, as the PC's
       BL   @BLASTQ            bomb and powder kegs sound (blast: 10
       BL   @SNDOFF            crashes), with no screen flash (Greg, Nov
EGW    MOV  *R10+,R0           2026)
       JEQ  EG0
       LI   R3,100             (about 5.5 s)
       BL   @FARCAL
       DATA PICWT,>6000
       BL   @FARCAL
       DATA PICOFF,>6000
EG0
       CLR  R0
       MOVB @C_SKILL_LEVEL,R0
       AI   R0,>100
       CI   R0,>0500
       JHE  EG0S
       MOVB R0,@C_SKILL_LEVEL
       SWPB R0                 TI: the menu shows it (SKLOK, start.asm)
       ORI  R0,>A500
       MOV  R0,@SKLOK
EG0S
EG1    BL   @FARCAL
       DATA CLS,>6002
       CLR  R4
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>68
       CB   @C_RESUME_GAME,@H3C
       JNE  EG2A
       BL   @FARCAL            TI: the win telegram laid out for the 32
       DATA WINTEL,>6008       columns, with colors (Greg's wording and
       JMP  EG3                colors, Nov 2026; telegram.asm, bank 4)
EG2A   LI   R2,>6A
EG2    LI   R0,1               TI: the telegram reflowed for 32 columns
       MOV  R0,@WRROW
       CLR  @WRCOL
       CLR  @WRSP
       DECT R10
       MOV  R2,*R10
       BL   @FARCAL
       DATA TIWRAP,>6004
       MOV  *R10+,R2
       INC  R2
       BL   @FARCAL
       DATA TIWRAP,>6004
EG3    LI   R0,>0100           wait for Return
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  EG3
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CB   @WS+3,@HCRE
       JNE  EG3
       CB   @C_RESUME_GAME,@H3C
       JNE  EG4
       BL   @WINSAV            TI: after a win, the new save (the new
EG4    B    @START             level, no game; Greg, Nov 2026), then
*                              (start_game) back to the title
HCRE   BYTE >0D
       EVEN
*---------------------------------------------------------------
* WINSAV (TI, Greg, Nov 2026): after a win, the game is saved with the
* new skill level and nothing to resume (resumeGame 0: the menu shows
* A, B and C), in memory and to DSK1 when there is one; silent (no disk
* or a disk error: memory only). The disk uses the name table, so it
* runs between the picture and the telegram.
*---------------------------------------------------------------
WINSAV DECT R10
       MOV  R11,*R10
       LI   R0,>8182           the screen off while it packs and saves
       BL   @VWTR
       MOVB @C_RESUME_GAME,R0
       DECT R10
       MOV  R0,*R10
       CLR  R0
       MOVB R0,@C_RESUME_GAME
       MOVB @C_ROOM_INDEX,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       BL   @FARCAL
       DATA SAVEV,>6002
       LI   R0,S9+>100         the rooms are not needed after a win (the
WSZ    CLR  *R0+               menu builds or copies the next bunker):
       MOV  R0,R0              zeros, so the save is only the variables
       JNE  WSZ                (the skill level) and packs small (Dec 2026)
       BL   @FARCAL
       DATA PACK,>600A
       MOV  @STFULL,R0
       JNE  WSV1
       BL   @FARCAL
       DATA DSAVE,>600A
WSV1   BL   @FARCAL            a clear screen, then on (the telegram)
       DATA CLS,>6002
       LI   R0,>81C2
       BL   @VWTR
       MOV  *R10+,R0
       MOVB R0,@C_RESUME_GAME
       MOV  *R10+,R11
       RT
       EVEN

* VOXTIM: after voice R6: the game's timer takes up again where the
* PC's would be: the voice's time, up to 5 ticks, counts as passed
* (main.asm TTICK makes it up: the waits that come next end at once), so
* the guards keep the PC's pace and the player is not held up longer
* than the voice (Greg, Nov 2026). Keeps R6.
VOXTIM CI   R6,7
       JHE  VXX
       MOV  R6,R3              its bytes: VOXTAB + voice * 6 + 4
       SLA  R3,1
       A    R6,R3
       SLA  R3,1
       MOV  @VOXTAB+4(R3),R3
       JEQ  VXX
       CLR  R2                 its ticks: 2 samples a byte, 6000 a second,
       LI   R0,165             18.2 ticks a second
       DIV  R0,R2
       CI   R2,5
       JLE  VX1
       LI   R2,5
VX1    DECT R10
       MOV  R11,*R10
       BL   @TREAD             the timer now, R2 ticks back
       LI   R0,TPER
       MPY  R2,R0              (R1 = R2 * TPER)
       A    R13,R1
       ANDI R1,>3FFF
       MOV  R1,@TLAST
       MOV  *R10+,R11
VXX    RT

* STBOX: the tiles each wanted stamp may cover (STNEW to STBXN; none:
* an empty box)
STBOX  DECT R10
       MOV  R11,*R10
       LI   R9,STNEW
       LI   R3,STBXN
SBX1   LI   R0,>7F80           empty: from 127 to -128
       MOV  R0,*R3
       MOV  R0,@2(R3)
       MOV  *R9,R5
       JEQ  SBX2
       CI   R5,>FFFF
       JEQ  SBX2
       LI   R1,STMBK           its header
       LI   R2,STHDR
       LI   R6,6
       BL   @FARCR
       MOV  @2(R9),R0          the place
       MOV  R0,R1
       ANDI R1,31
       SWPB R1                 column (high byte)
       SRL  R0,5
       SWPB R0                 row (high byte)
       MOVB @STHDR+2,*R3
       AB   R1,*R3
       MOVB @STHDR+3,@1(R3)
       AB   R1,@1(R3)
       MOVB @STHDR+4,@2(R3)
       AB   R0,@2(R3)
       MOVB @STHDR+5,@3(R3)
       AB   R0,@3(R3)
SBX2   AI   R3,4
       AI   R9,4
       CI   R9,STNEW+44
       JNE  SBX1
       MOV  *R10+,R11
       RT

