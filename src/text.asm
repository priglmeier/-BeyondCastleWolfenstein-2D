*****************************************************************
* Text output (bcw-rust: core.rs print_msg, locate_and_print,
* print_decimal; bios.rs teletype)
*
* The original prints on a 40 x 25 text grid; the TI shows rows
* 21-24 of it on tile rows 20-23 (row - 1), 4 columns to the left
* (column - 4). Characters 32-127 are font patterns 64-159.
*****************************************************************

*---------------------------------------------------------------
* TTYPE (teletype): character R0 high at the cursor (TICUR: row in
* the high byte, column in the low byte), as the PC BIOS does
*---------------------------------------------------------------
TTYPE  DECT R10
       MOV  R11,*R10
       MOV  @TICUR,R9
       CI   R0,>0700
       JEQ  TTX
       CI   R0,>0800
       JNE  TT1
       MOV  R9,R8
       ANDI R8,>00FF
       JEQ  TTWRAP
       DEC  R9                 backspace
       JMP  TTWRAP
TT1    CI   R0,>0D00
       JNE  TT2
       ANDI R9,>FF00           carriage return
       JMP  TTWRAP
TT2    CI   R0,>0A00
       JNE  TT3
       AI   R9,>0100           line feed
       JMP  TTWRAP
TT3    MOV  R0,R13             a character: draw it on the TI screen
       BL   @TTDRAW
       INC  R9
TTWRAP MOV  R9,R8
       ANDI R8,>00FF
       CI   R8,40
       JNE  TTROW
       ANDI R9,>FF00
       AI   R9,>0100
TTROW  CI   R9,>1900
       JL   TTSET
       AI   R9,->0100          (no scrolling on the TI)
TTSET  MOV  R9,@TICUR
TTX    MOV  *R10+,R11
       RT

* TTDRAW: character R13 high at text row/column R9 (TI tile row-1,
* column-4; off the TI screen: not drawn). The status rows (21-24)
* are kept whole (SHADOW) and redrawn to fit 32 columns (STREND).
TTDRAW MOV  R9,R0
       SRL  R0,8
       CI   R0,>15
       JL   TTD0
       CI   R0,>18
       JH   TTD0
       MOV  R9,R8              a status row: into the shadow
       ANDI R8,>00FF           R8 = column
       CI   R8,40
       JHE  TTDX
       AI   R0,->15            R0 = status row 0-3
       SLA  R0,3
       A    R0,R8              + row * 8
       SLA  R0,2
       A    R0,R8              + row * 32
       MOVB R13,@SHADOW(R8)
       MOV  R9,R0
       SRL  R0,8
       B    @STREND
TTD0   MOV  R9,R0
       SRL  R0,8
       DEC  R0                 TI row
       JLT  TTDX
       CI   R0,24
       JHE  TTDX
       MOV  R9,R8
       ANDI R8,>00FF
       AI   R8,-4              TI column
       JLT  TTDX
       CI   R8,32
       JHE  TTDX
       SLA  R0,5
       A    R8,R0
       AI   R0,>1800           name table
       ORI  R0,>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       CLR  R0
       MOVB R13,R0
       CI   R0,>2000
       JL   TTDX
       AI   R0,(64-32)*256    pattern 64 + (character - 32)
       MOVB R0,@VDPWD
TTDX   RT

* TTCLR: clear text row R0 high (original row) on the TI screen
TTCLR  MOV  R0,R8
       SRL  R8,8
       CI   R8,>15
       JL   TTC0
       CI   R8,>18
       JH   TTC0
       DECT R10                a status row: clear its shadow, then
       MOV  R11,*R10           redraw it and the row below (a long
       DECT R10                line wraps onto it)
       MOV  R8,*R10
       AI   R8,->15
       MOV  R8,R0
       SLA  R0,3
       SLA  R8,5
       A    R0,R8
       LI   R0,40
TTC1   MOVB @SPACEC,@SHADOW(R8)
       INC  R8
       DEC  R0
       JNE  TTC1
       MOV  *R10,R0
       BL   @STREND
       MOV  *R10+,R0
       INC  R0
       CI   R0,>18
       JH   TTC2
       BL   @STREND
TTC2   MOV  *R10+,R11
       RT
TTC0   SRL  R0,8
       DEC  R0
       SLA  R0,5
       AI   R0,>1800+>4000
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R8,32
       CLR  R0
TTCL1  MOVB R0,@VDPWD
       DEC  R8
       JNE  TTCL1
       RT

*---------------------------------------------------------------
* PRTMSG (print_msg): message BL. Keeps SI and DI.
*---------------------------------------------------------------
PRTMSG DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       DECT R10
       MOV  R6,*R10
       LI   R7,C_MESSAGES      R7 = TI address of the message
       CLR  R0
       MOVB @BL,R0
       JEQ  PM2
PM1    CLR  R8
       MOVB *R7,R8
       SWPB R8
       A    R8,R7              skip a message (its first byte: length)
       AI   R0,->0100
       JNE  PM1
PM2    SB   @BL,@BL
       CLR  R1
       MOVB *R7+,@WS+3         AX = length
       MOV  R1,R3
       DEC  R3                 CX = length - 1
PMLP   MOVB *R7+,@WS+3         AL = the next byte
       CLR  R0
       MOVB @WS+3,R0
       CI   R0,>FF00
       JNE  PMCH
       DECT R10
       MOV  R4,*R10
       DECT R10
       MOV  R3,*R10
       DECT R10
       MOV  R7,*R10
       BL   @PRTDEC            FFh: the number in DX
       MOV  *R10+,R7
       MOV  *R10+,R3
       MOV  *R10+,R4
       LI   R2,3
       JMP  PMNX
PMCH   LI   R2,>0E00
       MOVB R2,R1              AH = 0Eh
       LI   R2,3
       DECT R10
       MOV  R7,*R10
       BL   @TTYPE
       MOV  *R10+,R7
PMNX   DEC  R3
       JNE  PMLP
       MOV  *R10+,R6
       MOV  *R10+,R5
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* PRTDEC (print_decimal): DX in decimal, without leading zeros
*---------------------------------------------------------------
PRTDEC DECT R10
       MOV  R11,*R10
       LI   R2,8
       SB   @C_REMAINDER,@C_REMAINDER
PDLP   CLR  R3
       MOVB @C_DEC_LOOKUP+1(R2),R7   R7 = 1, 10, 100, 1000, 10000
       MOVB @C_DEC_LOOKUP(R2),@WS+15
PDSUB  C    R4,R7
       JL   PDDIG
       S    R7,R4
       INC  R3
       JMP  PDSUB
PDDIG  MOV  R3,R3
       JNE  PDOUT
       MOVB @C_REMAINDER,R0
       JNE  PDOUT
       MOV  R2,R2
       JNE  PDNX
PDOUT  AB   @ONE,@C_REMAINDER
       ORI  R3,>30
       LI   R1,>0E00
       MOVB @WS+7,@WS+3        AX = 0E00h + digit
       CLR  R0
       MOVB @WS+7,R0
       DECT R10
       MOV  R2,*R10
       BL   @TTYPE
       MOV  *R10+,R2
PDNX   DECT R2
       JOC  PDLP               until BX passes 0
       MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* LOCPRT (locate_and_print): message BL on the status line
*---------------------------------------------------------------
LOCPRT DECT R10
       MOV  R11,*R10
       DECT R10
       MOV  R5,*R10
       DECT R10
       MOV  R6,*R10
       DECT R10
       MOV  R2,*R10
       DECT R10
       MOV  R4,*R10
       CLR  R4
       LI   R6,>1B80
       LI   R3,>0228
       BL   @FARCAL
       DATA PUTSP,>6002        (bank 1)
       LI   R0,>1600           the TI status lines: the PC's put_sprite
       BL   @TTCLR             above clears text rows 22 and 23 (the
       LI   R0,>1700           guards' words, such as ALERT !, too)
       BL   @TTCLR
       MOV  *R10+,R13          DX
       MOV  *R10+,R2           BX
       MOV  *R10+,R6
       MOV  *R10+,R5
       DECT R10
       MOV  R13,*R10
       LI   R4,>1608
       BL   @FARCAL
       DATA LOCATE,>6002
       MOV  *R10+,R4
       BL   @PRTMSG
       MOV  *R10+,R11
       RT

* TIMSGC: message R2 word-wrapped from TI row 11 (a message on a
* cleared screen that is too long for 32 columns, as "You were blown
* up in the explosion !")
TIMSGC LI   R0,11
       MOV  R0,@WRROW
       CLR  @WRCOL
       CLR  @WRSP
       JMP  TIWRAP

*---------------------------------------------------------------
* TIWRAP: message R2 word-wrapped at the TI's 32 columns, from
* WRROW / WRCOL on (so two messages can follow on). Line breaks in
* the message become spaces; three line feeds in a row start the
* bottom row (the "Press return" line). Used for the end-of-game
* telegram, which the PC lays out for 40 columns.
*---------------------------------------------------------------
WRROW  EQU  >B0F4              TI row
WRCOL  EQU  >B0F6              TI column
WRLF   EQU  >B0F8              line feeds in a row
WRSP   EQU  >B0FA              a space is due before the next word
TIWRAP DECT R10
       MOV  R11,*R10
       LI   R1,C_MESSAGES      find message R2
TW0    MOV  R2,R2
       JEQ  TW1
       CLR  R0
       MOVB *R1,R0
       SWPB R0
       A    R0,R1
       DEC  R2
       JMP  TW0
TW1    CLR  R7
       MOVB *R1+,R7
       SWPB R7
       DEC  R7
       A    R1,R7              R7 = the end
       CLR  @WRLF
TWL    C    R1,R7
       JHE  TWX
       CLR  R0
       MOVB *R1,R0
       CI   R0,>0A00           a line feed
       JNE  TW2
       INC  R1
       INC  @WRLF
       MOV  @WRLF,R0
       CI   R0,3
       JNE  TWSP
       LI   R0,22              the bottom row
       MOV  R0,@WRROW
       CLR  @WRCOL
       CLR  @WRSP
       JMP  TWL
TW2    CI   R0,>0D00           a carriage return
       JEQ  TW3
       CI   R0,>2000           a space
       JNE  TWW
TW3    INC  R1
TWSP   SETO @WRSP
       JMP  TWL
TWW    CLR  @WRLF              a word: how long?
       MOV  R1,R3
TW4    C    R3,R7
       JHE  TW5
       CLR  R0
       MOVB *R3,R0
       CI   R0,>2000
       JEQ  TW5
       CI   R0,>0D00
       JEQ  TW5
       CI   R0,>0A00
       JEQ  TW5
       INC  R3
       JMP  TW4
TW5    MOV  R3,R4
       S    R1,R4              R4 = its length
       MOV  @WRCOL,R5
       JEQ  TW6                (no space at the start of a row)
       MOV  @WRSP,R0
       JEQ  TW6
       INC  R5                 the space
TW6    MOV  R5,R0
       A    R4,R0
       CI   R0,32
       JLE  TW7
       INC  @WRROW             does not fit: the next row
       CLR  R5
TW7    CLR  @WRSP
       MOV  @WRROW,R0          write the word at row, R5
       SLA  R0,5
       A    R5,R0
       AI   R0,>5800           name table >1800, write
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
TW8    MOVB *R1+,R0
       AI   R0,>2000           pattern 64 + (character - 32)
       MOVB R0,@VDPWD
       INC  R5
       C    R1,R3
       JL   TW8
       MOV  R5,@WRCOL
       JMP  TWL
TWX    MOV  *R10+,R11
       RT

*---------------------------------------------------------------
* STREND: redraw status row R0 (original row 21-24, TI row - 1) from
* its 40-column shadow so it fits the TI's 32 columns: kept in place
* when it fits there, moved left as far as needed, or (longer than 32)
* wrapped at a space onto the next row. Keeps R1-R7, R9-R15.
*---------------------------------------------------------------
SHADOW EQU  >AF60              4 rows x 40 characters
*---------------------------------------------------------------
* TIBOMB: the bomb's time on the TI. The PC prints TIME / BOMB / the
* count down the left margin (rows 2-4, columns 0-3), which the TI
* screen does not show; here "BOMB nnnn" goes at the right of the
* first status row (text row 21) while the bomb is carried or set
* (bombSet), and is cleared when it is gone (Greg, Nov 2026).
* Keeps R1-R12.
*---------------------------------------------------------------
TBCOL  EQU  28                 the text column (TI column 24)
TIBOMB DECT R10
       MOV  R11,*R10
       AI   R10,-8
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       MOV  R8,@6(R10)
       MOVB @C_BOMB_SET,R0
       JNE  TBON
* gone: clear it once
       CB   @SHADOW+TBCOL,@SPACEC
       JEQ  TBX
       LI   R1,SHADOW+TBCOL
       LI   R2,9
TBC1   MOVB @SPACEC,*R1+
       DEC  R2
       JNE  TBC1
       JMP  TBDRAW
TBON   LI   R1,SHADOW+TBCOL
       LI   R2,TBTXT
TBT1   MOVB *R2+,*R1+          "BOMB "
       CI   R2,TBTXT+5
       JL   TBT1
* the count (a little-endian word)
       MOVB @C_BOMB_TIMER+1,R3
       MOVB @C_BOMB_TIMER,@WS+7
       LI   R8,4               4 digits, right-aligned
       LI   R1,SHADOW+TBCOL+9
TBD1   CLR  R2
       DIV  @TB10,R2           R2 = R2:R3 / 10, R3 = the digit
       AI   R3,'0'
       SWPB R3
       DEC  R1
       MOVB R3,*R1
       MOV  R2,R3
       DEC  R8
       JEQ  TBDRAW
       MOV  R3,R3
       JNE  TBD1
TBD2   DEC  R1                 leading spaces
       MOVB @SPACEC,*R1
       DEC  R8
       JNE  TBD2
TBDRAW LI   R0,>15
       BL   @STREND            redraw the row
TBX    MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R8
       MOV  *R10+,R11
       RT
TBTXT  TEXT 'BOMB '
       EVEN
TB10   DATA 10
SPACEC BYTE ' '
ZEROB  BYTE 0
       EVEN
STREND DECT R10
       MOV  R11,*R10
       AI   R10,-14
       MOV  R1,*R10
       MOV  R2,@2(R10)
       MOV  R3,@4(R10)
       MOV  R4,@6(R10)
       MOV  R5,@8(R10)
       MOV  R6,@10(R10)
       MOV  R7,@12(R10)
       MOV  R0,R7
       DEC  R7                 R7 = TI row
       AI   R0,->15
       MOV  R0,R8
       SLA  R0,3
       SLA  R8,5
       A    R0,R8
       AI   R8,SHADOW          R8 = the shadow row
       MOV  R7,R0
       BL   @TQCLR             clear the TI row
       CLR  R1                 R1 = the first character
TQ1    CB   *R8,@SPACEC
       JNE  TQ2
       INC  R8
       INC  R1
       CI   R1,40
       JL   TQ1
       JMP  TQX                (empty)
TQ2    MOV  R8,R2              R2 = the last character + 1
       AI   R2,40
       S    R1,R2
TQ3    DEC  R2
       CB   *R2,@SPACEC
       JEQ  TQ3
       INC  R2
       MOV  R2,R3
       S    R8,R3              R3 = the length
       CI   R3,32
       JH   TQW
       MOV  R1,R4              fits: column - 4, moved left to fit
       AI   R4,-4
       JGT  TQ4
       CLR  R4
TQ4    MOV  R4,R0
       A    R3,R0
       CI   R0,32
       JLE  TQ5
       LI   R4,32
       S    R3,R4
TQ5    MOV  R7,R0
       BL   @TQPUT
       JMP  TQX
TQW    MOV  R8,R5              too long: the last space in the first 33
       AI   R5,32
TQW1   CB   *R5,@SPACEC
       JEQ  TQW2
       DEC  R5
       C    R5,R8
       JH   TQW1
       MOV  R8,R5              (no space: cut at 32)
       AI   R5,32
TQW2   MOV  R2,R6              R6 = the end
       MOV  R5,R2              the first part
       MOV  R5,R3
       S    R8,R3
       CLR  R4
       MOV  R7,R0
       BL   @TQPUT
       MOV  R7,R0              the rest on the next row
       INC  R0
       CI   R0,23
       JH   TQX
       BL   @TQCLR
TQW3   C    R5,R6
       JHE  TQX
       CB   *R5,@SPACEC
       JNE  TQW4
       INC  R5
       JMP  TQW3
TQW4   MOV  R5,R8
       MOV  R6,R3
       S    R5,R3
       CI   R3,32
       JLE  TQW5
       LI   R3,32
TQW5   CLR  R4
       MOV  R7,R0
       INC  R0
       BL   @TQPUT
TQX    MOV  *R10+,R1
       MOV  *R10+,R2
       MOV  *R10+,R3
       MOV  *R10+,R4
       MOV  *R10+,R5
       MOV  *R10+,R6
       MOV  *R10+,R7
       MOV  *R10+,R11
       RT
* TQCLR: clear TI row R0
TQCLR  SLA  R0,5
       AI   R0,>5800
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R0,32
TQC1   MOVB @ZEROB,@VDPWD
       DEC  R0
       JNE  TQC1
       RT
* TQPUT: R3 characters from R8 at TI row R0, column R4 (R0, R1 used)
TQPUT  SLA  R0,5
       A    R4,R0
       AI   R0,>5800
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       MOV  R8,R1
TQP1   MOVB *R1+,R0
       AI   R0,>2000           pattern 64 + (character - 32)
       MOVB R0,@VDPWD
       DEC  R3
       JNE  TQP1
       RT
