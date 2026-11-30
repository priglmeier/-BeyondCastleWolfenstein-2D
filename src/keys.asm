*****************************************************************
* Keyboard (bcw-rust: core.rs int16_peek, int16_get, getakey)
*
* KSCAN reads the TI keyboard and queues each newly pressed key as
* the PC key code the game expects (ASCII, lowercase letters).
* FCTN+9 (BACK) is Esc; SHIFT+; is ':'. CTRL+T or FCTN+T is the PC's
* Ctrl-T (14h, use the tool kit); CTRL+K or FCTN+K is Ctrl-K (0Bh, use
* the keys).
*****************************************************************

* KSCAN: scan the keyboard, queue new key presses.
* Changes R0, R7-R9, R12-R14.
KSCAN  DECT R10
       MOV  R11,*R10
       CLR  R14                R14 high: modifiers (1 FCTN, 2 SHIFT, 4 CTRL)
       CLR  R9                 column
KSCOL  LI   R12,>0024
       MOV  R9,R0
       SWPB R0
       LDCR R0,3               select the column
       LI   R12,>0006
       CLR  R7
       STCR R7,8               rows: 0 = pressed
       INV  R7
       ANDI R7,>FF00           R7 high = pressed keys in this column
       MOVB @KPREV(R9),R8
       MOVB R7,@KPREV(R9)
       SZCB R8,R7              new presses: pressed now, not before
       CI   R9,0
       JNE  KSKEYS
       MOVB @KPREV,R13         column 0: FCTN (row 4), SHIFT (row 5),
       ANDI R13,>7000          CTRL (row 6)
       SRL  R13,4              R13 high: 1 FCTN, 2 SHIFT, 4 CTRL
       MOVB R13,R14
KSKEYS MOV  R9,R13
       SLA  R13,3              table index of row 0
       SWPB R7                 low byte: bit 0 = row 0
KSROW  MOV  R7,R0
       JEQ  KSNEXT
       SRL  R7,1
       JNC  KSSKIP
       BL   @KMAP              R0 high = the key code (0: none)
       MOVB R0,R0
       JEQ  KSSKIP
       BL   @KPUSH
KSSKIP INC  R13
       JMP  KSROW
KSNEXT INC  R9
       CI   R9,6
       JL   KSCOL
       MOV  *R10+,R11
       RT

* KMAP: R0 high = the key code of key R13 (column x 8 + row)
KMAP   MOVB @KEYTAB(R13),R0
       MOVB R14,R8
       JEQ  KMAPX
       ANDI R8,>0500           FCTN or CTRL
       JEQ  KMAPS
       CI   R13,4*8+6          T: the tool kit (Ctrl-T)
       JNE  KMAPK
       LI   R0,>1400
       RT
KMAPK  CI   R13,2*8+1          K: the keys (Ctrl-K)
       JNE  KMAPE
       LI   R0,>0B00
       RT
KMAPE  ANDI R8,>0100           FCTN+9 = Esc
       JEQ  KMAP0
       CI   R13,2*8+5          FCTN+D: the debug copy on or off
       JNE  KMAPF              (DBGMIR, help.asm; no key code)
       INV  @DBGON
       JMP  KMAP0
KMAPF  CI   R13,1*8+3
       JNE  KMAP0
       LI   R0,>1B00
       RT
KMAP0  CLR  R0                 other FCTN and CTRL keys: none
       RT
KMAPS  CI   R13,5*8+1          SHIFT+; = ':'
       JNE  KMAPX
       LI   R0,>3A00
KMAPX  RT

* KPUSH: queue the key code in R0 high (if there is room)
KPUSH  CLR  R8
       MOVB @KQTAIL,R8
       SWPB R8
       MOVB R0,@KQBUF(R8)
       INC  R8
       ANDI R8,15
       SWPB R8
       CB   R8,@KQHEAD
       JEQ  KPFULL
       MOVB R8,@KQTAIL
KPFULL RT

* KEYTAB: key codes by column x 8 + row (TI keyboard matrix)
KEYTAB BYTE '=',' ',>0D,0,0,0,0,0
       BYTE '.','l','o','9','2','s','w','x'
       BYTE ',','k','i','8','3','d','e','c'
       BYTE 'm','j','u','7','4','f','r','v'
       BYTE 'n','h','y','6','5','g','t','b'
       BYTE '/',';','p','0','1','a','q','z'

*---------------------------------------------------------------
* INT16P (int16_peek): a key waiting? AX = it, zero flag clear;
* none: zero flag set
* INT16G (int16_get): wait for a key and take it: AX = the key
* GETAKY (getakey): throw away the keys waiting
*---------------------------------------------------------------
INT16P DECT R10
       MOV  R11,*R10
       BL   @KSCAN
       CB   @KQHEAD,@KQTAIL
       JEQ  I16PN
       CLR  R8
       MOVB @KQHEAD,R8
       SWPB R8
       CLR  R1
       MOVB @KQBUF(R8),@WS+3
       CLR  R0
       JMP  I16PX
I16PN  LI   R0,>0100
I16PX  MOVB R0,@FZF
       MOV  *R10+,R11
       RT

INT16G DECT R10
       MOV  R11,*R10
I16GL  BL   @KSCAN
       CB   @KQHEAD,@KQTAIL
       JEQ  I16GL
       CLR  R8
       MOVB @KQHEAD,R8
       SWPB R8
       CLR  R1
       MOVB @KQBUF(R8),@WS+3
       INC  R8
       ANDI R8,15
       SWPB R8
       MOVB R8,@KQHEAD
       MOV  *R10+,R11
       RT

GETAKY DECT R10
       MOV  R11,*R10
GAKL   LI   R0,>0100
       MOVB R0,R1              AH = 1
       BL   @INT16P
       MOVB @FZF,R0
       JNE  GAKX
       SB   R1,R1              AH = 0
       BL   @INT16G
       JMP  GAKL
GAKX   MOV  *R10+,R11
       RT
