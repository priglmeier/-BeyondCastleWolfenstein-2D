*****************************************************************
* The full-room redraw and the original's code-address tables
* (bcw-rust: draw.rs refresh_screen, main_loop.rs call_code,
* items.rs actionbranch)
*****************************************************************

*---------------------------------------------------------------
* CALLCD (call_code): R0 = an address in the original code; runs
* the TI routine for it.  A FARCAL stub in RAM (CCSTUB) makes the
* call, so the routine can be in any code bank.
*---------------------------------------------------------------
CCSTUB EQU  >A230
CALLCD LI   R7,CODEMP
CCL    MOV  *R7+,R8
       JEQ  CCBAD
       C    R8,R0
       JEQ  CCGO
       AI   R7,4
       JMP  CCL
CCGO   LI   R8,>06A0           BL @FARCAL
       MOV  R8,@CCSTUB
       LI   R8,FARCAL
       MOV  R8,@CCSTUB+2
       MOV  *R7+,@CCSTUB+4     the routine
       MOV  *R7,@CCSTUB+6      its bank
       LI   R8,>C2FA           MOV *R10+,R11
       MOV  R8,@CCSTUB+8
       LI   R8,>045B           RT
       MOV  R8,@CCSTUB+10
       DECT R10
       MOV  R11,*R10
       B    @CCSTUB
CCBAD  B    @HALT              an address with no TI routine
RETNOP RT

* original address, TI routine, bank
CODEMP DATA >110E,RETNOP,>6006     loc_ret_143 (vC74: nothing)
       DATA >3F7D,V3A84,>6006      vC74: a guard
       DATA >0EB1,VD1E,>6006       vC74: a closet
       DATA >0A8A,SPROC3,>6006     vC74: type 30h
       DATA >0E52,LOC121,>6006     vC74: a body
       DATA >0E06,VC82,>6006       vC74: an officer's desk
       DATA >0E9C,VD0B,>6002       vC74: the door bars
       DATA >204B,CLRCF,>6002      dflt_ret
       DATA >2049,SETCF,>6002      dflt_cy_ret
       DATA >4713,LOC531,>6002     v1967: a guard leaves
       DATA >219C,V1ED2,>6006      v1967: a closet
       DATA >4B8A,V450B,>6002      v1967: an officer
       DATA >4093,SOMEPR,>6006     v1e7a: the guard's turn
       DATA >218B,SPROC2,>6008     v1e7a: a closet
       DATA >214B,V1E88,>6008      v1e7a: a body
       DATA >4BE4,V455A,>6008      v1e7a: an officer
       DATA >4DA2,V46EA,>6008      v46da: which pass
       DATA >4DBE,LOC598,>6008     v46da: three digits of the combination
       DATA >4DEB,V4730,>6002      v46da
       DATA >4DFD,V4741,>6002      v46da
       DATA >49BE,V4370,>6008      v1da9: bumping into a guard
       DATA >2010,V1D83,>6008      v1da9: a closet with a secret passage
       DATA >1E08,SUB50,>6006      v1da9: a body
       DATA >3B89,QUITNR,>6008     ctrlRoutine: Esc
       DATA >22C3,QINV,>6008       ctrlRoutine: Return
       DATA >10DD,RSTTMR,>6008     ctrlRoutine: r
       DATA >103B,SETBMB,>6006     ctrlRoutine: b
       DATA >0406,FSTAID,>6008     ctrlRoutine: f
       DATA >0515,SWWEAP,>6008     ctrlRoutine: :
       DATA >0465,RETNOP,>6006     ctrlRoutine: loc_ret_53
       DATA >052A,DOSRCH,>6008     ctrlRoutine: space, the digits
       DATA >3149,RETNOP,>6006     v2cfc: aret (nothing in it)
       DATA >3038,V2D1C,>600A      v2cfc: bullets
       DATA >31CC,GETMRK,>6002     v2cfc: money
       DATA >30D2,V2DA8,>600A      v2cfc: passes
       DATA >31ED,CANTGT,>6002     v2cfc
       DATA >31F9,PRTOWN,>6002     v2cfc
       DATA >31FE,BADPNT,>6002     v2cfc
       DATA >312F,V2DFE,>6002      v2cfc: keys
       DATA >3203,CANTRD,>6002     v2cfc
       DATA >310B,V2DDB,>600A      v2cfc: a dagger
       DATA >307F,V2D5B,>600A      v2cfc: a first aid kit
       DATA >30AC,V2D85,>600A      v2cfc: a tool kit
       DATA >3152,V2E1F,>6002      v2cfc
       DATA >2F9D,NODAG,>6002      v2c84: drop the dagger
       DATA >2FA6,NOTOOL,>6002     v2c84: drop the tool kit
       DATA >2FAB,NOAID,>6002      v2c84: drop the first aid kit
       DATA >2FB4,V2CA2,>6002      v2c84: drop the bomb
       DATA 0

H08    BYTE >08
HF8    BYTE >F8
H40    BYTE >40
       EVEN

*---------------------------------------------------------------
* REFRSH (refresh_screen): redraw the whole room
*---------------------------------------------------------------
REFRSH DECT R10
       MOV  R11,*R10
       MOV  @RFQ,R0            TI: after walking into a wall the room is
       DECT R10                as it was: the flash's second XOR puts
       MOV  R0,*R10            every name back (SCRGRB, 0.1 s) instead
       JEQ  RF0                of clearing and drawing the room and its
       CLR  @RFQ               objects again (0.5 s; Greg, Nov 2026)
       BL   @FARCAL
       DATA SCRXOR,>6002
       JMP  RF1
RF0    BL   @FARCAL
       DATA CLS,>6002
RF1    BL   @FARCAL
       DATA PRTPAS,>6002
       BL   @FARCAL
       DATA SETHLT,>6002
       LI   R0,>FF00
       MOVB R0,@C_V4D5
       CLR  R2
RFL    DECT R10
       MOV  R2,*R10
       BL   @DRWSCR
       MOV  *R10+,R2
       CLR  R0
       MOVB R0,@C_V54F(R2)
       INC  R2
       CI   R2,>48
       JNE  RFL
       LI   R5,>80
RFO    DECT R10
       MOV  R5,*R10
       CLR  R0
       MOVB @C_V597(R5),R0
       ANDI R0,>F000
       MOVB R0,@WS+3
       JEQ  RFN
       MOVB @C_V598(R5),@BL
       BL   @SUB22
RFN    MOV  *R10+,R5
       AI   R5,>10
       CI   R5,>100
       JNE  RFO
       BL   @SUB26
       MOV  *R10+,R0
       JNE  RFX
       BL   @FARCAL            the TI screen (host.present)
       DATA TISHOW,>6000
RFX    MOV  *R10+,R11
       RT
RFQ    EQU  >B3FC              set: REFRSH after the wall flash (mainloop.asm)

*---------------------------------------------------------------
* SUB22: draw object SI of type AL through the vC74 table
*---------------------------------------------------------------
SUB22  MOV  R1,R0
       SWPB R0
       SRA  R0,8               AL, sign-extended
       SRL  R0,3
       MOV  R0,R1
       ANDI R2,>00FF
       MOV  R0,R6
       MOV  R0,R7
       MOVB @C_VC74+1(R7),R0
       MOVB @C_VC74(R7),@WS+1
       DECT R10
       MOV  R5,*R10
       DECT R10
       MOV  R11,*R10
       BL   @CALLCD
       MOV  *R10+,R11
       MOV  *R10+,R5
       RT

*---------------------------------------------------------------
* DRWSCR (draw_screen): walls and doors of cell BX
*---------------------------------------------------------------
DRWSCR DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R2,*R10
       BL   @FARCAL
       DATA GETSCR,>6002
       MOV  *R10,R2
       MOVB @C_V597(R2),@WS+7
       MOVB @WS+7,@C_V964
       MOVB @C_V964,R0
       ANDI R0,>0400
       JEQ  DS1
       DECT R10
       MOV  R4,*R10
       LI   R5,4
       BL   @FARCAL
       DATA PUTGFX,>6002
       MOV  *R10+,R4
DS1    MOVB @C_V964,R0
       ANDI R0,>0800
       JEQ  DS2
       BL   @DSPUSH
       AI   R6,>280
       LI   R5,4
       BL   @FARCAL
       DATA PUTGFX,>6002
       BL   @DSPOP
DS2    MOVB @C_V964,R0
       ANDI R0,>0100
       JEQ  DS3
       BL   @DSPUSH
       LI   R5,6
       BL   @FARCAL
       DATA PUTGFX,>6002
       BL   @DSPOP
DS3    MOVB @C_V964,R0
       ANDI R0,>0200
       JEQ  DS4
       BL   @DSPUSH
       MOVB @C_XPOS,R0
       MOVB @C_XPOS+1,@WS+1
       DECT R10
       MOV  R0,*R10
       AI   R4,8
       MOVB @WS+9,@C_XPOS
       MOVB R4,@C_XPOS+1
       LI   R5,6
       BL   @FARCAL
       DATA PUTGFX,>6002
       MOV  *R10+,R0
       MOVB R0,@C_XPOS
       MOVB @WS+1,@C_XPOS+1
       BL   @DSPOP
DS4    MOV  *R10+,R2
       MOVB @C_V964,R0
       ANDI R0,>1000
       JEQ  DSX
       MOVB @WS+5,@C_V4D5      the cell with the room's exit door
       MOVB @C_V4EE,R0
       SOCB @C_V4EE+1,R0
       JNE  DS5
       CLR  R0
       MOVB R0,@C_V4D6
       LI   R0,>0100
       MOVB R0,@C_V962
       LI   R0,>0700
       MOVB R0,@C_V961
       AI   R2,>10
       MOVB @WS+5,@C_V960
       BL   @FARCAL
       DATA SUB35,>6002
       INC  R2
       BL   @FARCAL
       DATA SUB35,>6002
DS5    CLR  @DSIGN             TI: the door's stamp (not the sign)
       BL   @FARCAL
       DATA SUB36,>6002
       LI   R0,>5500
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       BL   @FARCAL
       DATA SUB33,>6002
DSX    MOV  *R10+,R11
       RT
* keep DI and DX around a picture
DSPUSH DECT R10
       MOV  R6,*R10
       DECT R10
       MOV  R4,*R10
       RT
DSPOP  MOV  *R10+,R4
       MOV  *R10+,R6
       RT

*---------------------------------------------------------------
* SUB26 / LOC110: draw the player (and a dragged body, the bomb)
*---------------------------------------------------------------
SUB26  DECT R10
       MOV  R11,*R10
       ANDI R2,>00FF
       MOVB @C_MOVE_DIR,@BL
       MOVB @C_V70B(R2),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V10B8
       MOVB @C_V4E5,@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       MOV  *R10+,R11
LOC110 DECT R10
       MOV  R11,*R10
       INCT R4                 loc_110
       AI   R6,>140
       MOVB @WS+9,@C_XPOS
       MOVB R4,@C_XPOS+1
       MOVB @WS+13,@C_V4E6
       MOVB R6,@C_V4E6+1
       MOVB @WS+9,@C_V4E8
       MOVB R4,@C_V4E8+1
       ANDI R2,>00FF
       MOVB @C_GUN_DIR,@BL
       MOVB @C_V6DF(R2),R0
       MOVB @C_V6EA(R2),R7
       MOVB @C_V4D9,R8
       JEQ  S26A
       MOVB @C_V6F5(R2),R0
       MOVB @C_V700(R2),R7
S26A   MOVB R0,@WS+3
       MOVB R7,R1
       MOVB R0,@C_V10B3
       MOVB R7,@C_V10B5
       MOVB @C_BOMB_SET,R0
       JGT  S26B
       JEQ  S26B
       MOV  R2,R2
       JNE  S26C
       MOVB @C_V4DE,@BL
S26C   MOVB @WS+5,@C_V4DE
       MOVB @C_V72C(R2),@C_V10B7
       MOVB @C_V737(R2),R0
       MOVB R0,@WS+3
       MOVB R0,@C_V10B9
S26B   LI   R5,>1A
       BL   @FARCAL
       DATA PUTGFX,>6002
       CLR  R2                 a body being dragged
       MOVB @C_V4E5,@BL
       CLR  R5
       MOVB @C_V54F(R2),@WS+11
       JEQ  S26D
       CB   @C_V597(R5),@H40
       JNE  S26D
       BL   @SUB50
S26D   CLR  R2
       MOVB @C_V4E5,@BL
       CLR  R5
       MOVB @C_V557(R2),@WS+11
       JEQ  S26E
       CB   @C_V597(R5),@H40
       JNE  S26E
       BL   @SUB50
S26E   MOVB @C_BOMB_SET,R0     the placed bomb
       ANDI R0,>0100
       JEQ  S26X
       MOVB @C_V4F5,R0
       MOVB R0,@WS+3
       CB   @C_ROOM_INDEX,R0
       JNE  S26X
       CLR  R2
       MOVB @C_V4F6,@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       MOVB @C_V4DF,R0
       JNE  S26F
       AI   R4,4
S26F   INCT R4
       AI   R6,>3C0
       LI   R0,>4600
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
S26X   MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB50 / LOC196: a dragged body
*---------------------------------------------------------------
SUB50  MOVB @C_V59A(R5),R0
       JNE  LOC196
       SETO R0
       MOVB R0,@C_V59A(R5)
LOC196 DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB30,>6002
       LI   R0,>6100
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       INCT R4
       LI   R0,>6300
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA DRAW2S,>6002
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* V3A84: draw a guard (vC74 type 10h)
*---------------------------------------------------------------
V3A84  DECT R10
       MOV  R11,*R10
       MOVB @C_V4EE,R0
       JNE  L449
       CLR  R0
       MOVB R0,@C_V5A1(R5)
       MOVB R0,@C_V59A(R5)
       MOVB @C_V5A3(R5),R0
       JNE  V3A1
       MOVB R0,@WS+3
       BL   @FARCAL
       DATA SUB129,>6002
V3A1   MOVB @C_ROOM_INDEX,R0
       MOVB R0,@WS+3
       CB   R0,@C_V4DC
       JNE  L449
       MOVB @C_V4D1,R0
       JNE  L449
       MOV  *R10+,R11
       B    @LOC571
L449   MOVB @C_V598(R5),@BL
       BL   @FARCAL
       DATA GETSCR,>6002
       MOVB @C_V4E5,R0
       SB   @C_V598(R5),R0
       MOVB R0,@WS+3
       JEQ  L449Z
       CB   R0,@H08
       JEQ  L449Z
       CB   R0,@HF8
       JEQ  L449Z
       MOV  *R10+,R11
       B    @LOC451
L449Z  CLR  R0                 standing on the player: gone
       MOVB R0,@C_V597(R5)
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* VD1E: a closet (vC74 type 20h)
*---------------------------------------------------------------
VD1E   DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R2,*R10
       LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOV  *R10+,R2
       BL   @FARCAL
       DATA LOC124,>6002
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* VC82: an officer's desk (vC74 type 50h)
*---------------------------------------------------------------
VC82   MOVB @C_V4DC,R0
       MOVB R0,@WS+3
       CB   @C_ROOM_INDEX,R0
       JNE  VC82A
       B    @LOC571
VC82A  DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA SUB28,>6002
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SPROC3 (some_proc3): type 30h, drawn and updated each turn
*---------------------------------------------------------------
SPROC3 DECT R10
       MOV  R11,*R10
       MOVB @C_V4DC,R0
       MOVB R0,@WS+3
       CB   R0,@C_ROOM_INDEX
       JEQ  SP389
       DECT R10
       MOV  R5,*R10
       BL   @FARCAL
       DATA SUBWHT,>6002
       MOV  *R10+,R5
       LI   R0,>7E00
       MOVB R0,@WS+3
       MOVB @C_V4F3,R0
       JEQ  SP3A
       INC  R1
       MOVB @C_V599(R5),R0
       ANDI R0,>0100
       JEQ  SP3A
       LI   R0,>2000
       MOVB R0,@WS+3
SP3A   BL   @FARCAL
       DATA DRAW2S,>6002
       CLR  R2
       MOVB @C_V59A(R5),@BL
       JEQ  SP388
       MOVB @C_V598(R2),R0
       SB   @C_V598(R5),R0
       MOVB R0,@WS+3
       JEQ  SP389
       CB   R0,@HF8
       JEQ  SP389
       CLR  R0
       MOVB R0,@C_V59A(R5)
SP388  MOV  R5,R1
       CLR  R2
       MOVB @C_V598(R5),@BL
       MOVB @WS+11,@C_V54F(R2)
SP389  MOVB @C_V599(R5),R0
       AI   R0,>100
       MOVB R0,@C_V599(R5)
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* V1ED2: leaving the room, a closet (v1967 type 20h)
*---------------------------------------------------------------
V1ED2  DECT R10
       MOV  R11,*R10
       LI   R0,>F000
       MOVB R0,@C_V59B(R5)
       LI   R2,2
       BL   @FARCAL
       DATA LOCPRT,>6004
       MOVB @C_V18D2,R0
       JEQ  V1E1
       MOVB R0,@C_V59D(R5)
V1E1   CLR  R0
       MOVB R0,@WS+3
       MOVB R0,@C_V18D5
       MOVB R0,@C_V18D4
       MOVB R0,@C_DIGIT_COUNTER
       MOVB R0,@C_DOOR_OPEN_ATTEMPTS
       MOVB R0,@C_ALARM_BOX_ARMED
       MOVB R0,@C_V18D2
       MOVB R0,@C_V59B+1(R5)
       BL   @FARCAL
       DATA LOC124,>6002
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* ACTBR (actionbranch): leaving the room, every object gets a say
*---------------------------------------------------------------
ACTBR  DECT R10
       MOV  R11,*R10
       LI   R5,>80
ABL    DECT R10
       MOV  R5,*R10
       MOVB @C_V598(R5),@BL
       CLR  R0
       MOVB @C_V597(R5),@WS+1
       SRL  R0,3
       MOV  R0,R1
       MOV  R0,R6
       MOV  R0,R7
       MOVB @C_V1967+1(R7),R0
       MOVB @C_V1967(R7),@WS+1
       BL   @CALLCD
       MOV  *R10+,R5
       AI   R5,>10
       CI   R5,>100
       JNE  ABL
       BL   @FARCAL            loc_602
       DATA GALERT,>6004
       CLR  R0
       MOVB R0,@C_V4789
       MOVB R0,@C_V4789+1
       MOVB R0,@C_V4787
       MOVB R0,@C_V4787+1
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* Three pattern tables (Dec 2026): the real TMS9918A, in bitmap mode
* with fewer than three pattern tables (VDP register 4 & 3 not 3),
* shows sprites 8-31 that are in the top third again in the thirds
* below (Greg's TI and testers; JS99er emulates it, MAME does not). So
* VR4 is >03 and each pattern is in all three thirds; the color table
* stays shared (VR3 >9F).
* P3W: the 8 bytes at R1 into pattern address R0 (in the 1st third) +
* >0800 and + >1000. Changes R0, R13, R14.
* PAT3A: the whole 1st third's patterns into the 2nd and 3rd. Changes
* R0, R1, R3, R13, R14.
*---------------------------------------------------------------
P3W    DECT R10
       MOV  R11,*R10
       AI   R0,>0800
P3W1   DECT R10
       MOV  R0,*R10
       BL   @VWADR
       MOV  R1,R13
       LI   R14,8
P3W2   MOVB *R13+,@VDPWD
       DEC  R14
       JNE  P3W2
       MOV  *R10+,R0
       AI   R0,>0800
       CI   R0,>1800
       JL   P3W1
       MOV  *R10+,R11
       RT
PAT3A  DECT R10
       MOV  R11,*R10
       CLR  R3
PA1    MOV  R3,R0
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R1,STBUF
       LI   R14,8
PA2    MOVB @VDPRD0,*R1+
       DEC  R14
       JNE  PA2
       MOV  R3,R0
       LI   R1,STBUF
       BL   @P3W
       AI   R3,8
       CI   R3,>0800
       JL   PA1
       MOV  *R10+,R11
       RT

