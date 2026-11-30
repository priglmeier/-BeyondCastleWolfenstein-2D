*****************************************************************
* The help screen (menu key H): the manual's game control keys with
* the TI's keys, titled Keyboard Controls (Greg, Nov 2026). In bank 4,
* where there is room; start.asm draws the menu again afterwards.
*****************************************************************

* TIHELP: the help screen; any key goes back
TIHELP DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA CLS,>6002
       LI   R9,HLPTXT
HL1    MOV  *R9+,R0            each line: cell, text ending with 0
       JLT  HL3
       AI   R0,>5800           name table >1800, write
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
HL2    MOVB *R9+,R0
       JEQ  HL2X
       AI   R0,>2000           pattern 64 + (character - 32)
       MOVB R0,@VDPWD
       JMP  HL2
HL2X   INC  R9
       ANDI R9,>FFFE
       JMP  HL1
HL3    BL   @FARCAL
       DATA GETAKY,>6004
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL            wait for a key
       DATA INT16G,>6004
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* MEMCHK: the game needs the 32K memory expansion (its variables,
* the stack and the bunker live there). Without it (e.g. MAME with no
* PEB), a message on the console's screen instead of a crash.
*---------------------------------------------------------------
MEMCHK LIMI 0
       LWPI WS
       LI   R0,>A55A
       MOV  R0,@>A000
       INV  R0
       MOV  R0,@>2000
       C    @>2000,R0
       JNE  NO32K
       INV  R0
       C    @>A000,R0
       JNE  NO32K
       B    @START0
NO32K  LI   R0,>4000           the console's screen (names at >0000):
       SWPB R0                 clear it
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R1,768
       LI   R0,>2000
NO1    MOVB R0,@VDPWD
       DEC  R1
       JNE  NO1
       LI   R2,NOMSG
NO2    MOV  *R2+,R0            each line: name address (with >4000)
       JEQ  NO4
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
NO3    MOVB *R2+,R0
       JEQ  NO3X
       MOVB R0,@VDPWD
       JMP  NO3
NO3X   INC  R2
       ANDI R2,>FFFE
       JMP  NO2
NO4    JMP  NO4
NOMSG  DATA >4144             row 10, column 4 (>4000: write)
       TEXT 'BCW 2D NEEDS THE 32K'
       BYTE 0
       EVEN
       DATA >4184             row 12, column 4
       TEXT 'MEMORY EXPANSION.'
       BYTE 0
       EVEN
       DATA 0

*---------------------------------------------------------------
* DBGMIR (FCTN+D turns it on and off): each video frame, what the
* sprites show and why, copied into scratchpad bytes the JS99er
* debugger shows (free between the voice player's and the picture
* loader's runs at >8320, and unused at >8350, >83A0):
*   >8320->834F  the shown sprite table: y, x of sprites 0-23
*   >8350->835F  the room's 8 object slots: type, cell
*   >83A0 ROOMNO   >83A2 game room, player cell   >83A4 CHN
*   >83A6->83B5  CHST 0-7 (where each character starts)
*   >83B6->83BD  GVIS 0-7 (high bytes)   >83BE ROT (low byte), SATSH/>80
*---------------------------------------------------------------
DBGMIR MOV  @SATSH,R0          the table shown, read back from the VDP
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R1,>8320
       LI   R2,24
DM1    MOVB @VDPRD,*R1+        y
       MOVB @VDPRD,*R1+        x
       MOVB @VDPRD,R0          (pattern, color)
       MOVB @VDPRD,R0
       DEC  R2
       JNE  DM1
       MOV  @CURBAS,R2         the slots
       AI   R2,>80
       LI   R3,8
DM2    MOVB *R2,*R1+
       MOVB @1(R2),*R1+
       AI   R2,16
       DEC  R3
       JNE  DM2
       LI   R1,>83A0
       MOV  @ROOMNO,*R1+
       MOVB @C_ROOM_INDEX,*R1+
       MOVB @C_V4E5,*R1+
       MOV  @CHN,*R1+
       LI   R2,CHST
       LI   R3,8
DM3    MOV  *R2+,*R1+
       DEC  R3
       JNE  DM3
       LI   R2,GVIS
       LI   R3,8
DM4    MOVB *R2+,*R1+
       INC  R2
       DEC  R3
       JNE  DM4
       MOVB @ROT+1,*R1+
       MOV  @SATSH,R0
       SRL  R0,7
       SWPB R0
       MOVB R0,*R1
       RT

HLPTXT
       DATA 0*32+7
       TEXT 'Keyboard Controls'
       BYTE 0
       EVEN
       DATA 2*32+0
       TEXT 'Fire gun:'
       BYTE 0
       EVEN
       DATA 2*32+31
       TEXT 'L'
       BYTE 0
       EVEN
       DATA 3*32+0
       TEXT 'Holster gun:'
       BYTE 0
       EVEN
       DATA 3*32+31
       TEXT 'H'
       BYTE 0
       EVEN
       DATA 4*32+0
       TEXT 'Switch weapons:'
       BYTE 0
       EVEN
       DATA 4*32+31
       TEXT ':'
       BYTE 0
       EVEN
       DATA 5*32+0
       TEXT 'Drop and pick up bomb:'
       BYTE 0
       EVEN
       DATA 5*32+31
       TEXT 'B'
       BYTE 0
       EVEN
       DATA 6*32+0
       TEXT 'Reset bomb:'
       BYTE 0
       EVEN
       DATA 6*32+31
       TEXT 'R'
       BYTE 0
       EVEN
       DATA 7*32+0
       TEXT 'Use contents:'
       BYTE 0
       EVEN
       DATA 7*32+31
       TEXT 'U'
       BYTE 0
       EVEN
       DATA 8*32+0
       TEXT 'Show pass:'
       BYTE 0
       EVEN
       DATA 8*32+28
       TEXT '1-5'
       BYTE 0
       EVEN
       DATA 9*32+0
       TEXT 'Bribe guard$:'
       BYTE 0
       EVEN
       DATA 9*32+31
       TEXT 'M'
       BYTE 0
       EVEN
       DATA 10*32+0
       TEXT 'Use first aid kit:'
       BYTE 0
       EVEN
       DATA 10*32+31
       TEXT 'F'
       BYTE 0
       EVEN
       DATA 11*32+0
       TEXT 'Use tool kit:'
       BYTE 0
       EVEN
       DATA 11*32+26
       TEXT 'CTRL+T'
       BYTE 0
       EVEN
       DATA 12*32+23
       TEXT 'or FCTN+T'
       BYTE 0
       EVEN
       DATA 13*32+0
       TEXT 'Use keys:'
       BYTE 0
       EVEN
       DATA 13*32+26
       TEXT 'CTRL+K'
       BYTE 0
       EVEN
       DATA 14*32+23
       TEXT 'or FCTN+K'
       BYTE 0
       EVEN
       DATA 15*32+0
       TEXT 'End play and save:'
       BYTE 0
       EVEN
       DATA 15*32+26
       TEXT 'FCTN+9'
       BYTE 0
       EVEN
       DATA 16*32+0
       TEXT 'List supplies:'
       BYTE 0
       EVEN
       DATA 16*32+27
       TEXT 'ENTER'
       BYTE 0
       EVEN
       DATA 17*32+0
       TEXT 'Open door:'
       BYTE 0
       EVEN
       DATA 17*32+27
       TEXT 'SPACE'
       BYTE 0
       EVEN
       DATA 18*32+0
       TEXT 'Unlock door:'
       BYTE 0
       EVEN
       DATA 19*32+4
       TEXT 'Use # keys for 3 digit combo'
       BYTE 0
       EVEN
       DATA 20*32+0
       TEXT 'Search/drag:'
       BYTE 0
       EVEN
       DATA 20*32+21
       TEXT 'AIM + SPACE'
       BYTE 0
       EVEN
       DATA 23*32+4
       TEXT 'Press any key to go back.'
       BYTE 0
       EVEN
       DATA -1
