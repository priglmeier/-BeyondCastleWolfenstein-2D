*****************************************************************
* Moving between cells and rooms
* (bcw-rust: core.rs, draw.rs, main_loop.rs)
*
* Register convention for translated game code: R1-R6 stand for
* the 8086 registers AX, BX, CX, DX, SI, DI. Their low bytes
* (AL, BL, CL, DL) are at AL, BL, CL, DL below; the high bytes
* (AH, BH, CH, DH) are the registers' own high bytes, which MOVB
* uses directly. A Rust parameter named al or ah is passed in AL
* or AH.
*****************************************************************

AL     EQU  WS+3               low byte of R1 (AX)
BL     EQU  WS+5               low byte of R2 (BX)
CL     EQU  WS+7               low byte of R3 (CX)
DL     EQU  WS+9               low byte of R4 (DX)

*---------------------------------------------------------------
* DECBCD (decode_bcd): DL = BL and 7, DH = BL shr 3
*---------------------------------------------------------------
DECBCD CLR  R0
       MOVB @BL,R0
       SRL  R0,8
       MOV  R0,R4
       ANDI R4,7               DL
       SRL  R0,3
       SWPB R0
       SOC  R0,R4              DH
       RT

*---------------------------------------------------------------
* SUB24 (sub_24): AL = direction, BL = cell -> DL/DH moved
* column/row, BL = new cell
*---------------------------------------------------------------
SUB24  DECT R10
       MOV  R11,*R10
       BL   @DECBCD
       MOVB @AL,R1
       SRA  R1,8               AX = AL sign-extended
       MOV  R1,R2              BX = AX
       AB   @C_V6AF(R2),@DL
       AB   @C_V6BB(R2),R4
       CLR  R0
       MOVB R4,R0
       SLA  R0,3               DH shl 3 (high byte)
       SOCB @DL,R0
       MOVB R0,@BL
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOADRM (load_room_data): room AL from the 900h segment into the
* work area at v597
*---------------------------------------------------------------
LOADRM LI   R0,GVIS            TI: no guard drawn yet in this room
LRG    CLR  *R0+
       CI   R0,GVIS+16
       JL   LRG
       CLR  R0
       MOVB @AL,R0             R0 = room x 256
       MOVB R0,@C_ROOM_INDEX
       MOV  R0,R1              AX
       AI   R0,S9
       LI   R7,C_V597
       LI   R8,>100
LRLP   MOVB *R0+,*R7+
       DEC  R8
       JNE  LRLP
       MOV  R1,R5
       AI   R5,>100            SI
       LI   R6,>0697+>100      DI (original offset of v597 + 100h)
       CLR  R3
       RT

*---------------------------------------------------------------
* SAVERM (save_room_data): the work area back to the room it came
* from, then LOADRM for room AL
*---------------------------------------------------------------
SAVERM CLR  R0
       MOVB @C_ROOM_INDEX,R0
       AI   R0,S9
       LI   R7,C_V597
       LI   R8,>100
SRLP   MOVB *R7+,*R0+
       DEC  R8
       JNE  SRLP
       JMP  LOADRM

*---------------------------------------------------------------
* SUB75 (sub_75): the bomb moves with the player through the exit
*---------------------------------------------------------------
SUB75  CB   @C_V2ED1,@C_V4F5
       JNE  S75X
       CLR  R0
       MOVB @C_V4F6,R0
       SB   @C_V4D5,R0
       JEQ  S75SET
       CI   R0,>0100
       JNE  S75X
       INC  R2
S75SET MOVB R0,@C_V4F6
       MOVB @C_ROOM_INDEX,@C_V4F5
S75X   RT

*---------------------------------------------------------------
* SUB76 (sub_76): clear the 64 bytes at v505
*---------------------------------------------------------------
SUB76  LI   R0,C_V505
       LI   R7,>40
       CLR  R8
S76LP  MOVB R8,*R0+
       DEC  R7
       JNE  S76LP
       SETO R5                 SI = FFFFh
       SB   @AL,@AL            AL = 0
       RT

*---------------------------------------------------------------
* SUB77 (sub_77): AH = wall bit; where the player enters the next
* room through the top or bottom edge
*---------------------------------------------------------------
SUB77  ANDI R2,>00FF           BH = 0
       CLR  R7                 R7 high = DL = 0
       LI   R8,>0100           R8 high = DH = 1
       MOV  R2,R3
       ANDI R3,7               CX = BX and 7
       CLR  R0
       MOVB @C_MOVE_DIR,R0
       ANDI R0,>0C00           md (high byte)
       CI   R3,7
       JEQ  S77A
       MOVB @C_V598(R2),R9
       MOVB R1,R13
       INV  R13
       SZCB R13,R9             R9 = V598[bx] and AH
       JNE  S77A
*      neither: inc = md <> 0
       MOVB R0,R0
       JEQ  S77SET
       JMP  S77INC
*      loc_321: inc = md = 0
S77A   MOVB R0,R0
       JNE  S77SET
S77INC LI   R7,>0100           DL = 1
       LI   R8,>FF00           DH = FFh
S77SET MOVB R8,R4              DX = DH:DL
       MOVB R7,@DL
       MOVB R0,@AL             AL = md
       MOVB R7,@C_V4E5
       MOVB R8,@C_V2ED2
       RT

*---------------------------------------------------------------
* SUB78 (sub_78): AH = wall bit; the first open cell along the row
*---------------------------------------------------------------
SUB78  ANDI R2,>00FF           BH = 0
       MOV  R2,R3
       AI   R3,7               CX = BX + 7
       MOVB R1,R13
       INV  R13                R13 high = not AH
S78LP  MOVB @C_V597(R2),R9
       SZCB R13,R9
       JEQ  S78END
       INC  R2
       C    R2,R3
       JNE  S78LP
       LI   R2,3
S78END ANDI R2,7
       AB   @BL,@C_V4E5
       RT

*---------------------------------------------------------------
* SUB79 (sub_79): close off the edges of the room that lead nowhere
*---------------------------------------------------------------
SUB79  DECT R10
       MOV  R11,*R10
       MOVB @C_V5E2,R0
       JNE  S79B
       CLR  R2
       LI   R0,>0400
       MOVB R0,R1
       BL   @SUB81
S79B   MOVB @C_V5E3,R0
       JNE  S79C
       LI   R2,>40
       LI   R0,>0800
       MOVB R0,R1
       BL   @SUB81
S79C   MOVB @C_V5E0,R0
       JNE  S79D
       CLR  R2
       LI   R0,>0100
       MOVB R0,R1
       BL   @SUB80
S79D   MOVB @C_V5E1,R0
       JNE  S79E
       LI   R2,7
       LI   R0,>0200
       MOVB R0,R1
       BL   @SUB80
S79E   MOVB @C_V5E4,R0
       JNE  S79X
       LI   R2,>47
       LI   R0,>1000
S79LP  SZCB R0,@C_V597(R2)     clear bit 10h
       DEC  R2
       JOC  S79LP              until BX passes 0 (borrow)
       SETO R2
S79X   MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* SUB80 (sub_80): set wall bit AH in a column of cells (step 8)
* SUB81 (sub_81): set wall bit AH in a row of cells (step 1)
*---------------------------------------------------------------
SUB80  SOCB R1,@C_V597(R2)
       AI   R2,8
       CI   R2,>50
       JL   SUB80
       RT

SUB81  SOCB R1,@C_V597(R2)
       INC  R2
       MOV  R2,R0
       ANDI R0,7
       JNE  SUB81
       CLR  R3
       RT
