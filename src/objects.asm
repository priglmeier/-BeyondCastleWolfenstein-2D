*****************************************************************
* Objects in the room: closets, bodies, the desk, the door bars,
* the pass column (bcw-rust: draw.rs)
*****************************************************************

* SUB23 (sub_23): the cell the gun points at (BL = C0h: blocked or
* holstered)
SUB23  DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V4E5,@BL
       MOVB @C_GUN_DIR,R1
       SRA  R1,8               AX = gun direction, sign-extended
       MOV  R1,R6
       JEQ  S23C0
       CI   R1,2
       JEQ  S23A
       AI   R2,8
S23A   MOVB @C_V697(R6),R13
       INV  R13
       MOVB @C_V597(R2),R0
       SZCB R13,R0
       MOVB R0,@CL
       JNE  S23C0
       BL   @SUB24
       JMP  S23X
S23C0  LI   R0,>C000
       MOVB R0,@BL
S23X   MOV  *R10+,R11
       RT

* SUB27 (sub_27): the player's legs for the current direction
SUB27  MOVB @C_MOVE_DIR,@BL
       LI   R0,>7700
       CB   @BL,@TWO
       JNE  S27A
       LI   R0,>7500
S27A   MOVB R0,@C_V10B4
       ANDI R2,>00FF
       MOVB @C_V721(R2),@C_V10B0
       MOVB @C_V716(R2),@WS+3
       MOVB @WS+3,@C_V10B8
       RT
TWO    BYTE 2
       EVEN

* SUB28 (sub_28): a multi-cell object (desk / table) at SI
SUB28  DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       BL   @GETSCR
       AI   R6,>140
       MOV  R2,R7              saved BX
       MOV  R2,R8              bx
       LI   R3,1
       MOVB @C_V59B(R5),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>0500
       JL   S28A
       LI   R3,6
       DEC  R8
S28A   MOV  R5,R1              AX = SI
S28L   MOVB @WS+11,@C_V54F(R8)
       MOVB @WS+11,@C_V557(R8)
       INC  R8
       DEC  R3
       JNE  S28L
       MOV  R7,R2
       CLR  R1
       MOVB @C_V59B(R5),@WS+3
       MOV  R1,R5
       SLA  R5,1
       AI   R5,>0C
       BL   @PUTGFX
       MOV  *R10+,R11
       RT

* SUB29 (sub_29): object SI takes cell BX in the cell table
SUB29  MOVB @C_V54F(R2),@WS+3
       MOVB @WS+3,R0
       JEQ  S29X
       ANDI R1,>00FF           AH = 0
       C    R1,R5
       JEQ  S29X
       MOV  R1,R6
       MOVB @C_V597(R6),@WS+3
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>1000
       JEQ  S29X
       MOV  R5,R1
       MOVB @WS+11,@C_V59A(R5)
S29X   MOV  R5,R1
       MOVB @WS+11,@C_V54F(R2)
       RT

* SUB30 (sub_30): screen position of object SI
SUB30  DECT R10
       MOV  R11,*R10
       MOVB @C_V598(R5),@BL
       BL   @GETSCR
       AI   R6,>140
       INCT R4
       MOVB @DL,@C_XPOS
       MOVB R4,@C_XPOS+1
       MOV  *R10+,R11
       RT

* SUB33 (sub_33): the door's open-ness bars
SUB33  DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V4D5,@BL
       AI   R2,>10
       BL   @GETSCR
       INCT R4
       MOVB @C_V961,@BL
       MOVB @BL,R0
       JEQ  S33X
S33L   LI   R0,>7600
       MOVB R0,@WS+3
       DECT R10
       MOV  R2,*R10
       BL   @DRAW2S
       MOV  *R10+,R2
       DEC  R2
       JNE  S33L
S33X   MOV  *R10+,R11
       RT

* VD0B (vd0b): object type 60h
VD0B   DECT R10
       MOV  R11,*R10
       MOV  R5,R1
       MOVB @WS+11,@C_CTRL_KEY+1(R2)
       MOVB @WS+11,@C_V556(R2)
       BL   @GETSCR
       LI   R5,8
       BL   @PUTGFX
       MOV  *R10+,R11
       RT

* LOC124 (loc_124): a closet (open or shut); marks its cell
LOC124 DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V598(R5),@BL
       MOVB @C_V4DC,@WS+3
       CB   @C_ROOM_INDEX,@WS+3
       JNE  L124A
       SB   @C_V597(R5),@C_V597(R5)
       JMP  L124X
L124A  MOV  R5,R1
       MOVB @WS+11,@C_V54F(R2)
       MOVB @WS+11,@C_V557(R2)
       MOVB @C_V59B(R5),@WS+3
       CLR  R5
       MOVB @WS+3,R0
       JEQ  L124B
       LI   R5,2
L124B  BL   @GETSCR
       INCT R4
       MOVB @DL,@C_XPOS
       MOVB R4,@C_XPOS+1
       BL   @PUTGFX
L124X  MOV  *R10+,R11
       RT

* SUBWHT (sub_whatever): screen position of object SI (+4 if bit 2)
SUBWHT DECT R10
       MOV  R11,*R10
       CLR  R2
       MOVB @C_V598(R5),@BL
       BL   @GETSCR
       INCT R4
       MOVB @C_V598(R5),R0
       ANDI R0,>0400
       JEQ  SWHX
       AI   R4,4
SWHX   MOV  *R10+,R11
       RT

* PRTPAS (print_passes): the column of pass numbers
PRTPAS DECT R10
       MOV  R11,*R10
       MOVB R1,R9              keep AH
       LI   R6,>0C80
       CLR  R7
       MOVB @C_PASSES,R7
       SRL  R7,8               R7 = al
       LI   R0,>1400
       MOVB R0,@C_PASS_ROW
PPLP   SRL  R7,1               carry = the next pass bit
       JNC  PP1
       LI   R2,>1300
       MOVB @C_PASS_ROW,@BL
       JMP  PP2
PP1    LI   R2,>2020
PP2    MOVB @BL,@WS+3
       CLR  R4
       DECT R10
       MOV  R2,*R10
       BL   @DRAW2S
       MOV  *R10+,R2
       MOVB R2,@WS+3
       BL   @DRAW2S
       AI   R6,>280
       MOVB @WS+15,@WS+3       AL = al
       AB   @ONE,@C_PASS_ROW
       CB   @C_PASS_ROW,@P19
       JNE  PPLP
       MOVB R9,R1
       BL   @FARCAL            TI: the pass icons above the room
       DATA TIPASS,>6000
       MOV  *R10+,R11
       RT
P19    BYTE >19
       EVEN

* SCRGRB (screen_garbage): the flash when walking into a wall or in
* an explosion. The PC XORs ROM bytes over the screen (twice in a
* row puts it back); the TI XORs the 768 names of the tile screen with
* this bank's first 768 bytes, row by row (HASHT as the row buffer,
* free outside saving). AX ends as the original's: the last ROM word
* with AL = FFh.
SCRGRB DECT R10
       MOV  R11,*R10
       AI   R10,-6
       MOV  R7,*R10
       MOV  R8,@2(R10)
       MOV  R9,@4(R10)
       BL   @SGXOR
       JMP  SGB4
* SCRGRQ (TI, Greg, Nov 2026): SCRGRB's sound and timing with the
* screen left as it is (the win's blast over the end picture): the
* names are read and written back unchanged
SCRGRQ DECT R10
       MOV  R11,*R10
       AI   R10,-6
       MOV  R7,*R10
       MOV  R8,@2(R10)
       MOV  R9,@4(R10)
       LI   R7,>1800
SGQ1   MOV  R7,R0
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R8,HASHT
       LI   R0,32
SGQ2   MOVB @>8800,*R8+
       DEC  R0
       JNE  SGQ2
       MOV  R7,R0
       ORI  R0,>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R8,HASHT
       LI   R0,32
SGQ3   MOVB *R8+,@VDPWD
       DEC  R0
       JNE  SGQ3
       AI   R7,32
       CI   R7,>1B00
       JNE  SGQ1
       JMP  SGB4
* SCRXOR: the XOR alone, every register kept (REFRSH after a wall: the
* second XOR puts the screen back; no sound, so the PC's noise state
* stays as the PC's, Nov 2026)
SCRXOR AI   R10,-10
       MOV  R0,*R10
       MOV  R7,@2(R10)
       MOV  R8,@4(R10)
       MOV  R9,@6(R10)
       MOV  R11,@8(R10)
       BL   @SGXOR
       MOV  *R10+,R0
       MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       MOV  *R10+,R11
       RT
* SGXOR: the names XORed with the noise (changes R0, R7-R9)
SGXOR  DECT R10
       MOV  R11,*R10
       LI   R9,>6000           the noise
       LI   R7,>1800           name table, row by row
SGB1   MOV  R7,R0              read the row
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R8,HASHT
       LI   R0,32
SGB2   MOVB @>8800,*R8+
       DEC  R0
       JNE  SGB2
       MOV  R7,R0              write it back, XORed
       ORI  R0,>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R8,HASHT
       LI   R0,32
SGB3   MOVB *R8+,R11
       XOR  *R9+,R11           (a word; its high byte counts)
       DEC  R9
       MOVB R11,@VDPWD
       DEC  R0
       JNE  SGB3
       AI   R7,32
       CI   R7,>1B00
       JNE  SGB1
       MOV  *R10+,R11
       RT
SGB4   MOV  *R10+,R7
       MOV  *R10+,R8
       MOV  *R10+,R9
       LI   R6,>4000
       CLR  R3
       LI   R1,>0DFF
       BL   @FARCAL            (bank 2; with SGQ set, walking into a wall,
       DATA CRASHS,>6004       it runs silent: SNDTON, SNDNOI; Greg, Nov 2026)
       CLR  @SGQ
       MOV  *R10+,R11
       RT
