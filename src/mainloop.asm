*****************************************************************
* The main loop (bcw-rust: main_loop.rs main_loop_iter and the
* routines it calls)
*****************************************************************

HM01   BYTE >01
HM04   BYTE >04
HM05   BYTE >05
HM07   BYTE >07
HM08   BYTE >08
HM0E   BYTE >0E
HM30   BYTE >30
HM40   BYTE >40
HM50   BYTE >50
HM6C   BYTE >6C
HM72   BYTE >72
HMC0   BYTE >C0
       EVEN

* CF in FCF
SETCF4 LI   R7,>0100
       MOVB R7,@FCF
       RT
CLRCF4 CLR  R7
       MOVB R7,@FCF
       RT

* TICKW: one 18.2 Hz tick of the PC timer (the game's speed)
TICKW  DECT R10
       MOV  R0,*R10
       DECT R10
       MOV  R11,*R10
       BL   @TTICK
       MOV  *R10+,R11
       MOV  *R10+,R0
       RT

*---------------------------------------------------------------
* MLOOP: run the main loop (loc_298 jumps back here)
*---------------------------------------------------------------
MLOOP  LI   R10,>A100
ML1    BL   @MAINLP
       BL   @FARCAL            the TI screen: sprites and object tiles
       DATA TIUPD,>6000
       JMP  ML1

*---------------------------------------------------------------
* MAINLP (main_loop_iter): one pass of mainLoop
*---------------------------------------------------------------
MAINLP DECT R10
       MOV  R11,*R10
       MOVB @C_V4D5,R0
       JLT  L17
       BL   @SUB18
       MOVB @FCF,R0
       JNE  L17
       BL   @FARCAL
       DATA LOC299,>6006
       B    @MLX
L17    ANDI R2,>00FF
       MOVB @C_V4E5,@BL
       MOVB @C_V4EE,R0
       MOVB R0,@WS+3
       MOVB R0,@C_V505(R2)
       MOVB @C_V4ED,R0
       JEQ  L18
       BL   @FARCAL            walked into a wall
       DATA GETAKY,>6004
       BL   @FARCAL
       DATA SUB26,>6006
       BL   @PRTBMB
       SETO @SGQ               TI: no crash sound for a wall
       BL   @FARCAL
       DATA SCRGRB,>6002
       SETO @RFQ               (REFRSH: the flash off again, no redraw)
       BL   @FARCAL
       DATA REFRSH,>6006
       CLR  R0
       MOVB R0,@WS+3
       MOVB R0,@C_V4ED
       MOVB R0,@C_MOVE_DIR
       MOVB R0,@C_GUN_DIR
       B    @MLX
L18    MOVB @C_V4EE,R0
       AI   R0,>100
       MOVB R0,@C_V4EE
       JNE  L18A
       BL   @FARCAL
       DATA SUB76,>6002
       MOVB @C_V4EF,R0
       AI   R0,>100
       MOVB R0,@C_V4EF
L18A   CB   @C_V4D3,@HM01
       JNE  L18B
       BL   @FARCAL
       DATA SETHLT,>6002
L18B   BL   @FARCAL
       DATA GALERT,>6004
       LI   R0,>0100
       MOVB R0,@C_EASYFLAG
       BL   @CHKALM
       BL   @KYBDJS
       BL   @FARCAL
       DATA GETAKY,>6004
       BL   @PRTBMB
       MOVB @C_MOVE_DIR,@BL
       CB   @BL,@C_V0D
       JEQ  L21
       MOVB @BL,@C_V0E
L21    MOVB @C_V4F0,R0         actions in progress
       JEQ  L22
       MOVB @C_MOVE_DIR,R0
       JNE  L27T
       MOVB @C_GUN_DIR,R0
       MOVB R0,@WS+3
       CB   R0,@C_V12
       JNE  L27T
       MOVB @C_BULLETS,R0
       MOVB R0,@WS+3
       CB   R0,@C_V13
       JNE  L27T
       MOVB @C_V4F0,R0
       AI   R0,->100
       MOVB R0,@C_V4F0
       JNE  L22
       MOVB @C_V4F1+1,R5
       MOVB @C_V4F1,@WS+11
       CI   R5,>80
       JL   L22
       BL   @FARCAL
       DATA SRCHRS,>600A
       JMP  L28
L27T   JMP  L27
L22    MOVB @C_V4F8,R0         setting the bomb timer
       JEQ  L25
       MOVB @C_MOVE_DIR,R0
       JNE  L27T
       MOVB @C_V4F8,R0
       AI   R0,->100
       MOVB R0,@C_V4F8
       JNE  L28T
       LI   R0,>E800           bombTimer = 1000 (03E8h)
       MOVB R0,@C_BOMB_TIMER
       LI   R0,>0300
       MOVB R0,@C_BOMB_TIMER+1
       LI   R2,>4E             "Done !"
       BL   @FARCAL
       DATA LOCPRT,>6004
L28T   JMP  L28
L25    MOVB @C_V504,R0         first aid
       JEQ  L26
       MOVB @C_MOVE_DIR,R0
       JNE  L27
       MOVB @C_V504,R0
       AI   R0,->100
       MOVB R0,@C_V504
       JNE  L28
       MOVB @C_AID_KITS,R0
       AI   R0,->100
       MOVB R0,@C_AID_KITS
       BL   @FARCAL
       DATA CLRHLT,>6002
       LI   R2,>4E
       BL   @FARCAL
       DATA LOCPRT,>6004
       JMP  L28
L26    MOVB @C_V4D8,R0         switching weapons
       JEQ  L28
       MOVB @C_MOVE_DIR,R0
       JNE  L27
       BL   @FARCAL
       DATA SUB5,>6002
       JMP  L28
L27    LI   R2,2               moving cancels it
       BL   @FARCAL
       DATA LOCPRT,>6004
       CLR  R1
       CLR  R0
       MOVB R0,@C_V4F0
       MOVB R0,@C_V4F1
       MOVB R0,@C_V4F1+1
       MOVB R0,@C_V4F8
       MOVB R0,@C_V504
       MOVB R0,@C_V4D8
L28    CLR  R0
       MOVB @C_V4D3,R0
       MOV  R0,R7
       SRL  R0,1
       MOVB R0,@C_V4D3
       ANDI R7,>0100
       JNE  L29
       MOVB @C_V0E,R0
       MOVB R0,@WS+3
       MOVB R0,@C_V0F
       JEQ  L29
       LI   R0,>0100
       MOVB R0,@C_SPEAKER_DELAY
       CLR  R0
       MOVB R0,@C_CLICK_SOUND
       LI   R0,>0400
       MOVB R0,@C_CLICK_SOUND+1
       BL   @FARCAL
       DATA FOOTST,>6004
L29    MOVB @C_V0F,@BL
       MOVB @BL,@C_MOVE_DIR
       MOVB @BL,@C_V0D
       CLR  R0
       MOVB @C_HEALTH,R0
       MOV  R0,R7
       SRL  R0,1
       MOVB R0,@C_HEALTH
       ANDI R7,>0100
       JNE  L32
       BL   @FARCAL
       DATA SUB27,>6002
       BL   @GETPOS
       LI   R3,>303
       BL   @FARCAL
       DATA PUTSP,>6002
       MOVB @C_V4E5,@BL
       MOVB @C_MOVE_DIR,R1
       SRA  R1,8
       ANDI R2,>00FF
       MOV  R1,R5
       MOVB @C_V597(R2),R0
       MOVB @C_V766(R5),R7
       INV  R7
       SZCB R7,R0
       JNE  L29B
       MOVB @C_V59F(R2),R0
       MOVB @C_V75A(R5),R7
       INV  R7
       SZCB R7,R0
       MOVB R0,@WS+3
       JNE  L29C
       BL   @SUB25
       JMP  L32
L29B   MOVB R0,@WS+3
L29C   BL   @FARCAL
       DATA LOC47,>6002
       B    @MLX
L32    MOVB @C_MOVE_DIR,R0
       JNE  L36
       MOVB @C_CTRL_KEY,R0     loc_34: a key command
       SOCB @C_CTRL_KEY+1,R0
       JEQ  L36
       BL   @CHKBRB
       MOVB @C_CTRL_KEY+1,R2
       MOVB @C_CTRL_KEY,@BL
       MOV  R2,R2
       JEQ  L36
       MOV  R2,R7
       CI   R7,>1A
       JL   L34A
       LI   R7,>18
L34A   AI   R7,->11
       SLA  R7,1
       MOV  R7,R2
       MOVB @C_CTRL_ROUTINE+1(R7),R0
       MOVB @C_CTRL_ROUTINE(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
L36    MOVB @C_CTRL_KEY+1,R7
       MOVB @C_CTRL_KEY,@WS+15
       CI   R7,>17
       JNE  L36A
       BL   @FARCAL
       DATA HOLSTR,>6002
L36A   MOVB @C_CTRL_KEY+1,R7
       MOVB @C_CTRL_KEY,@WS+15
       CI   R7,>19
       JNE  L38
       BL   @FARCAL
       DATA SHOOT,>6006
L38    BL   @FARCAL
       DATA GALERT,>6004
       CLR  R0
       MOVB R0,@C_EASYFLAG
       BL   @CHKALM
       MOVB @C_V0D,R0
       MOVB R0,@WS+3
       MOVB R0,@C_MOVE_DIR
       CLR  R0
       MOVB @C_V4D3,R0
       MOV  R0,R7
       SRL  R0,1
       MOVB R0,@C_V4D3
       ANDI R7,>0100
       JEQ  L39
       BL   @LOC49
       B    @MLX
L39    MOVB @C_MOVE_DIR,@WS+3  where the step leads
       MOVB @C_V4E5,@BL
       BL   @FARCAL
       DATA SUB24,>6002
       MOVB @BL,@C_V14
       MOVB @WS+9,@C_V10
       MOVB R4,@C_V10+1
       MOVB @WS+9,R0
       JLT  L39L
       CB   R0,@HM08
       JHE  L39R
       MOVB R4,R0
       JLT  L39U
       CB   R0,@HM08
       JHE  L39D
       JMP  L43
L39L   BL   @FARCAL
       DATA LOC305,>6006
       JMP  MLX
L39R   BL   @FARCAL
       DATA LOC308,>6006
       JMP  MLX
L39U   BL   @FARCAL
       DATA LOC309,>6006
       JMP  MLX
L39D   BL   @FARCAL
       DATA LOC310,>6006
       JMP  MLX
L43    ANDI R1,>00FF           something in the way?
       ANDI R2,>00FF
       MOV  R2,R7
       MOVB @C_V54F(R2),@WS+3
       JEQ  L44
       MOV  R1,R5
       CB   @C_V597(R5),@HM30
       JNE  L45
L44    MOVB @C_V557(R7),@WS+3
       JEQ  L46
       MOV  R1,R5
       CB   @C_V597(R5),@HM30
       JEQ  L46
L45    MOVB @WS+3,R0
       JEQ  L46
       CB   R0,@HM40
       JEQ  L46
       BL   @SUB58
       MOVB @FCF,R0
       JEQ  L46
       BL   @FARCAL
       DATA LOC47,>6002
       JMP  MLX
L46    CLR  R2                 can the player step there?
       MOVB @C_V14,@BL
       MOVB @C_MOVE_DIR,R1
       SRA  R1,8
       MOV  R1,R5
       MOVB @C_V597(R2),R0
       MOVB @C_V742(R5),R7
       INV  R7
       SZCB R7,R0
       JNE  L46B
       MOVB @C_V59F(R2),R0
       MOVB @C_V74E(R5),R7
       INV  R7
       SZCB R7,R0
       MOVB R0,@WS+3
       JNE  L46C
       MOVB @BL,@C_V4E5        loc_48: the step
       MOVB @C_MOVE_DIR,R0
       JEQ  L48A
       LI   R0,>0100
       MOVB R0,@C_SPEAKER_DELAY
       CLR  R0
       MOVB R0,@C_CLICK_SOUND
       LI   R0,>0200
       MOVB R0,@C_CLICK_SOUND+1
       BL   @FARCAL
       DATA FOOTST,>6004
L48A   BL   @LOC49
       JMP  MLX
L46B   MOVB R0,@WS+3
L46C   BL   @FARCAL
       DATA LOC47,>6002
MLX    MOV  *R10+,R11
       RT

* DI = v4e6, DX = v4e8 (the player's screen position)
GETPOS MOVB @C_V4E6+1,R6
       MOVB @C_V4E6,@WS+13
       MOVB @C_V4E8+1,R4
       MOVB @C_V4E8,@WS+9
       RT

*---------------------------------------------------------------
* LOC49: redraw the player
*---------------------------------------------------------------
LOC49  CLR  R0
       MOVB @C_HEALTH,R0
       MOV  R0,R7
       SRL  R0,1
       MOVB R0,@C_HEALTH
       ANDI R7,>0100
       JNE  L49X
       DECT R10
       MOV  R11,*R10
       BL   @GETPOS
       LI   R3,>303
       BL   @FARCAL
       DATA PUTSP,>6002
       BL   @FARCAL
       DATA SUB26,>6006
       MOV  *R10+,R11
L49X   RT

*---------------------------------------------------------------
* SUB25: the player half a step on (walking)
*---------------------------------------------------------------
SUB25  DECT R10
       MOV  R11,*R10
       ANDI R2,>00FF
       MOVB @C_V4E5,@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       ANDI R2,>00FF
       MOVB @C_MOVE_DIR,@BL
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
       BL   @FARCAL
       DATA LOC110,>6006
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB18: the room's exit door (CF clear = walked out through it)
*---------------------------------------------------------------
SUB18  DECT R10
       MOV  R11,*R10
       SETO R0
       MOVB R0,@C_V4D2
       MOVB @C_V4D6,R0
       JEQ  L92
       CB   R0,@HM01
       JNE  S18A
       BL   @FARCAL
       DATA SUB19,>6002
       CLR  R0
       MOVB @C_V503,R0
       CI   R0,>0A00
       JHE  S18A
       CLR  R0
       MOVB R0,@C_V503
       MOVB R0,@C_V4D2
S18A   MOVB @C_V4D6,R0
       AI   R0,->100
       MOVB R0,@C_V4D6
       B    @S18C
L92    MOVB @C_V962,R0
       JEQ  L95
       MOVB @C_V961,R0
       MOVB R0,@WS+3
       JNE  L92A
       MOVB @C_V960,@BL
       BL   @FARCAL
       DATA SUB34,>6002
       CLR  R0
       MOVB R0,@C_V962
       JMP  S18C
L92A   CB   R0,@HM05
       JNE  L92B
       CLR  R2
       MOVB @C_V960,@BL
       INC  R2
       BL   @FARCAL
       DATA SUB34,>6002
L92B   MOVB @C_V961,R0
       AI   R0,->100
       MOVB R0,@C_V961
       BL   @FARCAL
       DATA SUB33,>6002
       LI   R0,>2000
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       JMP  S18C
L95    MOVB @C_V961,R0
       MOVB R0,@WS+3
       CB   R0,@HM07
       JHE  L98
       MOVB R0,R0
       JNE  L95B
       CLR  R2
       MOVB @C_V4D5,@BL
       AI   R2,8
       CB   @BL,@C_V4E5
       JEQ  L98
       MOVB @C_V54F(R2),R0
       JNE  S18S
       MOVB @C_V960,@BL
       BL   @FARCAL
       DATA SUB35,>6002
       JMP  L97
L95B   CB   R0,@HM04
       JNE  L97
       LI   R2,9               loc_96
       MOVB @C_V4D5,R0
       AI   R0,>0900
       MOVB R0,@BL
       CB   R0,@C_V4E5
       JEQ  L98
       MOVB @C_V54F(R2),R0
       JNE  S18S
       MOVB @C_V960,@BL
       INC  R2
       BL   @FARCAL
       DATA SUB35,>6002
L97    MOVB @C_V961,R0
       AI   R0,>100
       MOVB R0,@C_V961
       BL   @FARCAL
       DATA SUB33,>6002
       JMP  S18C
L98    MOVB @C_V4D5,@BL
       CB   @BL,@C_V4E5
       JEQ  S18Z
       INC  R2
       CB   @BL,@C_V4E5
       JEQ  S18Z
S18S   BL   @FARCAL
       DATA SUB20,>6002
S18C   BL   @SETCF4
       JMP  S18X
S18Z   BL   @FARCAL
       DATA SUB20,>6002
       BL   @CLRCF4
S18X   MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* PRTBMB (print_bombtime), then every object's turn (loc_999)
* and more guards while the alarm rings (loc_8999)
*---------------------------------------------------------------
PRTBMB DECT R10
       MOV  R11,*R10
       MOVB @C_BOMB_SET,R0
       JEQ  L999
       MOVB @C_BOMB_TIMER+1,R0
       MOVB @C_BOMB_TIMER,@WS+1
       DEC  R0
       MOVB @WS+1,@C_BOMB_TIMER
       MOVB R0,@C_BOMB_TIMER+1
       MOV  R0,R0
       JNE  PB1
       CLR  R4
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>50
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @DETBMB
       MOVB @FCF,R0
       JEQ  L999
       BL   @FARCAL
       DATA LOC634,>6006
PB1    LI   R4,>200
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>48
       BL   @FARCAL
       DATA PRTMSG,>6004
       LI   R2,>49
       MOVB @C_BOMB_TIMER+1,R4
       MOVB @C_BOMB_TIMER,@WS+9
       CI   R4,1000
       JHE  PB2
       INC  R2
PB2    CI   R4,100
       JHE  PB3
       INC  R2
PB3    CI   R4,10
       JHE  PB4
       INC  R2
PB4    BL   @FARCAL
       DATA PRTMSG,>6004
L999   BL   @FARCAL            TI: the bomb's time where the TI shows it
       DATA TIBOMB,>6004
       LI   R5,>80
L99L   BL   @FRMCHK            TI: a video frame due? served between objects
       DECT R10
       MOV  R5,*R10
       CLR  R2
       MOVB @C_V598(R5),@BL
       CLR  R0
       MOVB @C_V597(R5),@WS+1
       SRL  R0,3
       MOV  R0,R1
       MOV  R0,R6
       MOV  R0,R7
       MOVB @C_V1E7A+1(R7),R0
       MOVB @C_V1E7A(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
       MOV  *R10+,R5
       AI   R5,>10
       CI   R5,>100
       JNE  L99L
       MOVB @C_V4F3,R0         loc_8999
       JEQ  L89X
       JLT  L89X
       LI   R0,175*256
       MOVB R0,@C_V18D1
       CB   @C_ROOM_INDEX,@HM01
       JEQ  L89X
       MOVB @C_V503,R0
       JNE  L89X
       CLR  R0
       MOVB R0,@C_V384F
       BL   @SUB105
L89X   MOVB @C_V503,R0
       AI   R0,->100
       MOVB R0,@C_V503
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* DETBMB (detonate_bomb): CF set = you blew yourself up
*---------------------------------------------------------------
DETBMB DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB R0,@C_V4F3
       BL   @FARCAL
       DATA SUB144,>6002
       MOVB @C_V4F5,R0
       MOVB R0,@WS+3
       JEQ  DBF
       CB   R0,@C_ROOM_INDEX
       JEQ  DBF
       BL   @FARCAL            blastPass
       DATA BLAST,>6006
       MOVB @C_V4F5,@C_V4DC
       CLR  R0
       MOVB R0,@WS+3
       MOVB R0,@C_V18D1
       MOVB R0,@C_BOMB_SET
       MOVB R0,@C_V4F5
       MOVB R0,@C_V4F6
       MOVB R0,@C_V4F7
       LI   R0,>0100
       MOVB R0,@C_V4F3
       BL   @FARCAL
       DATA SUB104,>6002
       BL   @CLRCF4
       JMP  DBX
DBF    BL   @FARCAL            blastFail
       DATA BLAST,>6006
       BL   @FARCAL
       DATA CLS,>6002
       LI   R4,>0C04
       BL   @FARCAL
       DATA LOCATE,>6002
       LI   R2,>5C             (TI: word-wrapped for 32 columns)
       BL   @FARCAL
       DATA TIMSGC,>6004
       BL   @SETCF4
DBX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* CHKALM (check_alarm), NOALM (no_alarm), TSTFIR
* (test_fire_button); the speaker path (no Sound Blaster)
*---------------------------------------------------------------
CHKALM DECT R10
       MOV  R11,*R10
       CLR  R0
       MOVB R0,@C_SHOOT_FLAG
       MOVB @C_V4F3,R0
       JEQ  NOALM
       JLT  NOALM
       SETO R0
       MOVB R0,@C_ALARM_SOUNDING
       CLR  R13                TI: the PC's siren: the speaker turns
       MOVB @C_V18D1,@WS+27    over every v18d1 rounds of about 50 us
       LI   R0,11              (one tone of about 10000 / v18d1 Hz,
       MPY  R0,R13             rising as v18d1 counts down), for the
       MOV  R14,R13            loop's 2560 rounds (8 frames, 4 on a
       CI   R13,1023           faster PC): divider v18d1 * 11, at most
       JLE  CAS1               1023 (109 Hz, the chip's lowest)
       LI   R13,1023
CAS1   CI   R13,10
       JHE  CAS2
       LI   R13,10
CAS2   MOV  @TCOUNT,R0         TI: the bell rings on and off, about
       ANDI R0,15              once a second (8 ticks on, 8 off; Greg,
       CI   R0,8               Nov 2026): on, it sounds to the end of
       JHE  CAS4               the 8 ticks
       NEG  R0
       AI   R0,8               ticks left
       MOV  R0,R14
       SLA  R14,1
       A    R0,R14             frames: about 3 a tick
       INC  R14
       BL   @SNDTON
CAS4
       LI   R4,>0A00
       MOVB @C_CPU_TYPE,R0
       JEQ  CA1
       SRL  R4,1
* TI: the PC's loop only counts (its
CA1
*                              speaker turns are the tone SNDTON plays):
*                              its 2560 rounds (8 frames; 4 on a faster
*                              PC) are video frames here, waited with
*                              FRMW so the keys and sprites keep going
*                              while the siren sounds; the fire key is
*                              checked as often as on the PC
CAL    MOV  R4,R0
       CI   R0,>0A00           (8 frame waits for its 10 checks, 4 for 5)
       JEQ  CA2
       CI   R0,>0500
       JEQ  CA2
       BL   @FRMW
CA2    DECT R10
       MOV  R4,*R10
       BL   @TSTFIR
       MOV  *R10+,R4
       AI   R4,->100
       MOV  R4,R0
       ANDI R0,>FF00
       JNE  CAL
       BL   @TICKW
       BL   @TICKW
       MOVB @C_V18D1,R0
       JEQ  CAX
       AI   R0,->100
       MOVB R0,@C_V18D1
CAX    MOV  *R10+,R11
       RT
NOALM  LI   R5,>80
       CLR  R2
NAL    CB   @C_V597(R5),@HM50
       JNE  NAL1
       INCT R2
NAL1   AI   R5,>10
       CI   R5,>100
       JNE  NAL
* TI: the step comes as soon as a key or the joystick asks for it,
* but steps stay ten ticks apart, as on the PC. A wait ends early on
* input once the last step is ten ticks old (TOWE: the ticks still
* owed), and the wait just before a step is put off to after it.
* Only the timing changes; the game state is the same.
       MOV  @QAMODE,R0         QA runs (tools/qa.py): the PC's waits,
       JEQ  NALQ               five ticks each, so that the game reads
       LI   R3,>0500           the keyboard as often as the PC
NQ1    BL   @NTICK
       AI   R3,->100
       JNE  NQ1
       JMP  NALX
NALQ   MOVB @C_EASYFLAG,R0
       JEQ  NALB               the second wait, just before the step
       LI   R3,>0500           the first wait: five ticks, or the ticks
       CB   @TOWE,R3           owed if more
       JLE  NAL2
       CLR  R3
       MOVB @TOWE,R3
NAL2   BL   @NTICK
       AI   R3,->100
       JEQ  NALX
       BL   @INPUT
       MOV  R0,R0
       JEQ  NAL2
       MOVB @TOWE,R0
       JNE  NAL2
       JMP  NALX
NALB   MOVB @C_V0D,R0
       JEQ  NALB1
       LI   R0,>0A00           a step: the next one in ten ticks
       MOVB R0,@TOWE
       BL   @TSTFIR
       JMP  NALX
NALB1  LI   R3,>0500           no step: five ticks, or until input
       JMP  NAL2
NALX   CLR  R3
       MOV  *R10+,R11
       RT
* NTICK: one tick, testing the fire button (keeps R3)
NTICK  DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R3,*R10
       BL   @TICKW
       BL   @TSTFIR
       MOV  *R10+,R3
       MOVB @TOWE,R0
       JEQ  NT1
       AI   R0,->100
       MOVB R0,@TOWE
NT1    MOV  *R10+,R11
       RT
* INPUT: R0 not 0 when a key is waiting or joystick 1 is pushed
INPUT  CLR  R0
       CB   @KQHEAD,@KQTAIL
       JNE  IN1
       LI   R12,>0024
       LI   R0,>0600           column 6: joystick 1
       LDCR R0,3
       LI   R12,>0006
       CLR  R0
       STCR R0,5               fire, left, right, down, up (0 = pushed)
       ANDI R0,>1F00
       XOR  @IN1F,R0
       RT
IN1    SETO R0
       RT
IN1F   DATA >1F00
TOWE   EQU  >A22A              TI: ticks until the next step may come
TSTFIR MOVB @C_SHOOT_FLAG,R0
       JNE  TFX
       DECT R10
       MOV  R11,*R10
       LI   R0,>0100
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  TF9
       CB   @WS+3,@HM6C
       JNE  TF9
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       BL   @FARCAL
       DATA SHOOT,>6006
       MOVB @C_SHOOT_FLAG,R0
       AI   R0,>100
       MOVB R0,@C_SHOOT_FLAG
TF9    MOV  *R10+,R11
TFX    RT

*---------------------------------------------------------------
* KYBDJS (kybd_joystick): the demo's recorded keys, or the keyboard
*---------------------------------------------------------------
KYBDJS DECT R10
       MOV  R11,*R10
       MOVB @C_START_KEY,R0
       JEQ  L70
       LI   R0,>0100           demo: Esc or Enter gets you out
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  L65
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>1B00           TI: Esc or Enter: straight to the menu (Greg,
       JEQ  L64                Nov 2026; the PC's Esc restarted the program,
       CI   R0,>0D00           and on the TI that meant the disk read and
       JNE  L65                the 30 s title again)
L64    LI   R10,>A100          (the demo's game is dropped)
       BL   @SNDOFF
       LI   R1,>000D           AL = Return: LOC8 starts the menu
       BL   @FARCAL
       DATA LOC8,>600A
L65    CLR  R0
       MOVB R0,@C_CTRL_KEY
       MOVB R0,@C_CTRL_KEY+1
       MOVB @C_DEMO_KEY_PTR+1,R9
       MOVB @C_DEMO_KEY_PTR,@WS+19
       MOVB @C_V4EE+1,R2
       MOVB @C_V4EE,@BL
       MOV  R9,R7
       BL   @DSW
       C    R8,R2
       JNE  L65N
       INCT R9
       MOV  R9,R7
       BL   @DSB
       DECT R10
       MOV  R0,*R10            the key
       INC  R9
L65L   MOV  R9,R7
       BL   @DSW
       C    R8,R2
       JNE  L65E
       AI   R9,3
       JNE  L65L
L65E   MOVB @WS+19,@C_DEMO_KEY_PTR
       MOVB R9,@C_DEMO_KEY_PTR+1
       MOV  *R10+,R0
       ANDI R0,>7F00
       CI   R0,>4000
       JL   L65K
       AI   R0,>2000
L65K   MOVB R0,@WS+3
       MOV  R9,R5
       BL   @FARCAL
       DATA CHKKEY,>6002
       JMP  KJX
L65N   MOV  R9,R5
       JMP  KJX
L70    CLR  R0
       MOVB R0,@C_CTRL_KEY
       MOVB R0,@C_CTRL_KEY+1
       BL   @JOYINI
       CB   @C_CODE_MODIFY,@HM72
       JNE  L71
       MOVB @FCF,R0
       JNE  L71
       MOVB @BL,@WS+3
       BL   @FARCAL
       DATA LOC74,>6002
L71    LI   R0,>0100
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16P,>6004
       MOVB @FZF,R0
       JNE  KJX
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL
       DATA INT16G,>6004
       BL   @FARCAL
       DATA CHKKEY,>6002
KJX    MOV  *R10+,R11
       RT

* JOYINI (joystick_init): joystick 1 (keyboard column 6: fire, left,
* right, down, up; 0 = pushed). BL = the stick's position as the PC
* numbers it (0-8: the q w e d c x z a s keys; 8 = centered), fire +
* a direction: 9-16 (aim the gun: the i o p ; / . , k keys), fire
* centered: 19h (shoot). As on the PC, pushing the stick up (1) turns
* the joystick on (codeModify = 72h); until then a centered stick
* reads 4, what the PC reads with no game port, so the game runs
* exactly as the Rust port's. CF set = the same as last time.
JOYINI DECT R10
       MOV  R11,*R10
       LI   R12,>0024
       LI   R0,>0600           column 6: joystick 1
       LDCR R0,3
       LI   R12,>0006
       CLR  R7                 R7 = x: 0 left, 1 centered, 2 right
       INC  R7
       TB   1
       JEQ  JOY1
       DEC  R7
JOY1   TB   2
       JEQ  JOY2
       INC  R7
JOY2   CLR  R8                 R8 = y: 0 up, 1 centered, 2 down
       INC  R8
       TB   4
       JEQ  JOY3
       DEC  R8
JOY3   TB   3
       JEQ  JOY4
       INC  R8
JOY4   SLA  R8,2               the grid index (y * 3 + x) ...
       MOV  R8,R0
       SRL  R0,1
       A    R0,R8              (R8 = y * 6, so halve it below)
       SRL  R8,1
       A    R7,R8
       CLR  R0
       MOVB @JOYPOS(R8),R0     ... as the PC's position
       TB   0                  fire
       JEQ  JOY6
       CI   R0,>0800
       JNE  JOY5
       LI   R0,>1900           fire, centered: shoot
       JMP  JOY7
JOY5   AI   R0,>0900           fire + a direction: aim
       JMP  JOY7
JOY6   CI   R0,>0800           centered, no fire
       JNE  JOY7
       CB   @C_CODE_MODIFY,@HM72
       JEQ  JOY7
       LI   R0,>0400           (joystick not on yet: the PC's no-port 4)
JOY7   CI   R0,>0100           up turns the joystick on
       JNE  JOY8
       MOVB @HM72,@C_CODE_MODIFY
JOY8   LI   R1,>1020
       CLR  R3
       LI   R4,>0201
       MOVB R0,@BL
       MOV  *R10+,R11
       CB   R0,@C_V733
       MOVB R0,@C_V733
       JNE  JOYNC
       B    @SETCF4
JOYNC  B    @CLRCF4
* the stick (y * 3 + x) as the PC's position 0-8
JOYPOS BYTE 0,1,2,7,8,3,6,5,4
       EVEN

* DSB: R0 high = byte at offset R7 of the original data segment
* (0000-2FFF in ROM, 3000-6FFF in RAM at >C000).  Keeps R1-R9.
DSB    DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R1,*R10
       DECT R10
       MOV  R2,*R10
       CI   R7,>3000
       JHE  DSB9
       MOV  R7,R2
       MOV  R2,R0
       SRL  R0,13
       SLA  R0,1
       LI   R1,DSBK
       A    R0,R1
       ANDI R2,>1FFF
       AI   R2,>6000
       BL   @FARBR
       JMP  DSBX
DSB9   CI   R7,>7000
       JHE  DSBZ
       MOVB @>9000(R7),R0
       JMP  DSBX
DSBZ   CLR  R0
DSBX   MOV  *R10+,R2
       MOV  *R10+,R1
       MOV  *R10+,R11
       RT
* DSW: R8 = the little-endian word at offset R7
DSW    DECT R10
       MOV  R11,*R10
       BL   @DSB
       MOVB R0,@WS+17
       INC  R7
       BL   @DSB
       MOVB R0,R8
       DEC  R7
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* CHKBRB (check_bribe_key): a pass key or $ while stopped
*---------------------------------------------------------------
CHKBRB MOVB @C_V4C6,R0
       JEQ  CBX
       LI   R2,5
       MOVB @C_CTRL_KEY+1,R1
       MOVB @C_CTRL_KEY,@WS+3
CBL    CB   @WS+3,@C_V3D(R2)
       JEQ  CBF
       DEC  R2
       JLT  CBX
       JMP  CBL
CBF    DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA BRIBE,>6006
       CLR  R0
       MOVB R0,@C_CTRL_KEY
       MOVB R0,@C_CTRL_KEY+1
       MOV  *R10+,R11
CBX    RT

*---------------------------------------------------------------
* SUB58: bumping into object SI (through the v1da9 table)
*---------------------------------------------------------------
SUB58  DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       MOVB @C_V598(R5),@BL
       CLR  R0
       MOVB @C_V597(R5),@WS+1
       SRL  R0,3
       MOV  R0,R1
       MOV  R0,R6
       MOV  R0,R7
       MOVB @C_V1DA9+1(R7),R0
       MOVB @C_V1DA9(R7),@WS+1
       BL   @FARCAL
       DATA CALLCD,>6006
       MOV  *R10+,R5
       MOV  *R10+,R11
       RT

* V4370: stabbing a guard with the dagger (CF clear = stabbed)
V4370  MOVB @C_V4D9,R0
       JEQ  V43C
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB23,>6002
       MOV  *R10+,R11
       CB   @BL,@HMC0
       JHE  V43C
       ANDI R2,>00FF
       CLR  R1
       MOVB @C_V54F(R2),@WS+3
       C    R1,R5
       JNE  V43C
       MOV  R1,R2
       MOVB @C_V598(R2),R0
       MOVB R0,@WS+3
       CB   R0,@C_V598(R5)
       JNE  V43C
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB134,>6006
       MOV  *R10+,R11
       B    @CLRCF4
V43C   B    @SETCF4

* V1D83: a closet with a secret passage: walk through it
V1D83  MOVB @C_V5A1(R5),R0
       MOVB R0,@WS+3
       CB   R0,@C_V4DC
       JEQ  V1DC
       CB   @C_V599(R5),@HM0E
       JNE  V1DC
       MOVB @C_V59B(R5),R0
       JNE  V1DC
       MOV  R2,R1
       INC  R1
       CB   @WS+3,@C_V4E5
       JEQ  LOC298
V1DC   B    @SETCF4

* LOC298: through the secret passage into another room
LOC298 MOVB @C_V5A0(R5),R0
       AI   R0,>100
       MOVB R0,@C_V4E5
       MOVB @C_V5A1(R5),R0
       DECT R10
       MOV  R0,*R10
       BL   @FARCAL
       DATA ACTBR,>6006
       MOV  *R10+,R0
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SAVERM,>6002
       LI   R0,>FF00
       MOVB R0,@WS+3
       LI   R0,>00FF
       BL   @FARCAL
       DATA LOC312,>6006
       B    @MLOOP

*---------------------------------------------------------------
* The key commands (ctrlRoutine table)
*---------------------------------------------------------------
* QUITNR (quit_n_reboot, Esc): save the game in memory (SAVEGM)
QUITNR DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SAVEGM,>600A
       MOV  *R10+,R11
       RT

* QINV (q_inventory, Return)
QINV   DECT R10
       MOV  R11,*R10
       CLR  R4
       MOVB @C_BULLETS,@WS+9
       LI   R2,>27
       BL   @FARCAL
       DATA LOCPRT,>6004
       CLR  R4
       MOVB @C_MARKS,@WS+9
       LI   R2,>28
       BL   @FARCAL
       DATA PRTMSG,>6004
       BL   @FARCAL
       DATA FULINV,>6006
       MOV  *R10+,R11
       RT

* RSTTMR (reset_timer, r): set the bomb's timer
RSTTMR MOVB @C_BOMB_SET,R0
       JLT  RTTX
       CB   @C_V4F5,@C_ROOM_INDEX
       JNE  RTTX
       CB   @C_V4F6,@C_V4E5
       JNE  RTTX
       DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       ANDI R0,>0F00
       JNE  RTT1
       LI   R0,>1400
RTT1    MOVB R0,@WS+3
       MOVB R0,@C_V4F8
       LI   R2,>4D
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R11
RTTX    RT

* FSTAID (first_aid, f)
FSTAID MOVB @C_AID_KITS,R0
       JEQ  FAIX
       DECT R10
       MOV  R11,*R10
FAI1    BL   @FARCAL
       DATA GETRND,>6000
       MOVB @WS+3,R0
       ANDI R0,>1400
       JEQ  FAI1
       MOVB R0,@WS+3
       MOVB R0,@C_V504
       LI   R2,>51
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R11
FAIX    RT

* SWWEAP (switch_weapons, :)
SWWEAP MOVB @C_NUM_DAGGERS,R0
       JEQ  SWWX
       DECT R10
       MOV  R11,*R10
       LI   R2,>4F
       BL   @FARCAL
       DATA LOCPRT,>6004
       LI   R0,>0500
       MOVB R0,@C_V4D8
       MOV  *R10+,R11
SWWX    RT

* DOSRCH (do_search, space): search what is here or in front
DOSRCH DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V4E5,@BL
       ANDI R1,>00FF
       MOV  R2,R7
       MOVB @C_V54F(R2),@WS+3
       JEQ  DS58
       MOV  R1,R5
       CB   @C_V597(R5),@HM30
       JNE  DS60
DS58   MOVB @C_V557(R7),@WS+3
       JEQ  DS59
       MOV  R1,R5
       CB   @C_V597(R5),@HM30
       JNE  DS60
DS59   BL   @FARCAL
       DATA SUB23,>6002
       CI   R2,>C0
       JHE  DSRX
       MOVB @C_V54F(R2),@WS+3
       JEQ  DSRX
       MOV  R1,R5
DS60   MOVB @C_GUN_DIR,R0
       MOVB R0,@WS+3
       MOVB R0,@C_V12
       MOVB @C_BULLETS,R0
       MOVB R0,@WS+3
       MOVB R0,@C_V13
       CLR  R0
       MOVB R0,@C_MOVE_DIR
       BL   @FARCAL
       DATA SBMOVE,>600A
DSRX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* The save without the rooms' unused bytes (Dec 2026): bytes >51->7F
* of rooms 1-63 are never used (zeros), so the packer leaves them out
* and the bunker fits the save memory left with three pattern tables
* (redraw.asm PAT3A). SQZ: S9 squeezed in place to PKLEN bytes (room 0,
* then each room's >00->50 and >80->FF). UNSQ: back, with zeros.
* UNSQX: UNSQ after LOADSV has unpacked a whole game (R3 = PKLEN;
* not for LOADHD's variables or no save, R3 smaller). Change R0-R4.
*---------------------------------------------------------------
SQZ    LI   R0,S9+>100
       LI   R1,S9+>100
       LI   R4,63
SQ1    MOV  R1,R2
       LI   R3,>51
SQ2    MOVB *R2+,*R0+
       DEC  R3
       JNE  SQ2
       MOV  R1,R2
       AI   R2,>80
       LI   R3,>80
SQ3    MOVB *R2+,*R0+
       DEC  R3
       JNE  SQ3
       AI   R1,>100
       DEC  R4
       JNE  SQ1
       RT
UNSQX  CI   R3,PKLEN          (R3: LOADSV's bytes unpacked)
       JL   USQX
UNSQ   LI   R1,S9+>3F00        room 63 down to room 1, from the top
       LI   R0,S9+PKLEN
USQ1    MOV  R1,R2
       AI   R2,>100
       LI   R3,>80
USQ2    DEC  R0
       DEC  R2
       MOVB *R0,*R2
       DEC  R3
       JNE  USQ2
       LI   R3,>2F
USQ3    DEC  R2
       SB   *R2,*R2
       DEC  R3
       JNE  USQ3
       LI   R3,>51
USQ4    DEC  R0
       DEC  R2
       MOVB *R0,*R2
       DEC  R3
       JNE  USQ4
       AI   R1,->100
       CI   R1,S9
       JNE  USQ1
USQX    RT

