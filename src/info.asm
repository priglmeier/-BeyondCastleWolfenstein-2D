*****************************************************************
* The options menu's light blue lines and the info screen (Greg,
* Nov 2026). TXLIST is the telegram's WINTEL (telegram.asm) for a
* list in this bank: a colored character gets a pattern of its own
* (160 on, free on these screens) with the font's pixels and the
* color; color 0 is the font's white.
*****************************************************************
TXLIST DECT R10
       MOV  R11,*R10
       LI   R5,160*8           the next pattern of our own (its address)
TX1    MOV  *R9+,R7            where: row * 32 + column
       JLT  TXX
       MOV  *R9+,R4            the color (high byte; 0: the font's white)
TX2    CLR  R1
       MOVB *R9+,R1
       JEQ  TX6
       AI   R1,>2000           its pattern: character + 32
       MOV  R4,R4
       JEQ  TX4
       CI   R1,>4000           (a space stays a space)
       JEQ  TX4
       MOV  R1,R0              the font's pixels: pattern * 8
       SRL  R0,5
       SWPB R0
       MOVB R0,@VDPWA
       SWPB R0
       MOVB R0,@VDPWA
       LI   R2,STBUF
       LI   R3,8
TX3    MOVB @VDPRD0,*R2+
       DEC  R3
       JNE  TX3
       MOV  R5,R0              into our pattern
       BL   @VWADR
       LI   R2,STBUF
       LI   R3,8
TX3W   MOVB *R2+,@VDPWD
       DEC  R3
       JNE  TX3W
       MOV  R5,R0              and its colors
       AI   R0,>2000
       BL   @VWADR
       LI   R3,8
TX3C   MOVB R4,@VDPWD
       DEC  R3
       JNE  TX3C
       MOV  R5,R1              R1 high = the pattern's number
       SLA  R1,5
       AI   R5,8
TX4    MOV  R7,R0              the name
       AI   R0,>1800
       BL   @VWADR
       MOVB R1,@VDPWD
       INC  R7
       JMP  TX2
TX6    INC  R9
       ANDI R9,>FFFE
       JMP  TX1
TXX    BL   @FARCAL            TI: into the 2nd and 3rd thirds
       DATA PAT3A,>6006
       MOV  *R10+,R11
       RT

* MNUCOL: the menu's headings in light blue, the help and info lines
MNUCOL DECT R10
       MOV  R11,*R10
       LI   R9,MNUCTX
       BL   @TXLIST
       MOV  *R10+,R11
       RT

* TIINFO: the info screen (I on the menu); any key goes back
TIINFO DECT R10
       MOV  R11,*R10
       BL   @FARCAL
       DATA CLS,>6002
       LI   R9,INFTXT
       BL   @TXLIST
       BL   @FARCAL
       DATA GETAKY,>6004
       CLR  R0
       MOVB R0,R1
       BL   @FARCAL            wait for a key
       DATA INT16G,>6004
       MOV  *R10+,R11
       RT

* the lists: row * 32 + column, color, the text; -1 at the end
MNUCTX DATA 0,>7100
       TEXT 'Skill level:'
       BYTE 0
       EVEN
       DATA 96,>7100
       TEXT 'Select option by letter:'
       BYTE 0
       EVEN
       DATA 22*32+8,0
       TEXT 'Press H for help'
       BYTE 0
       EVEN
       DATA 23*32+8,0
       TEXT 'Press I for info'
       BYTE 0
       EVEN
       DATA -1
INFTXT DATA 0*32,>7100
       TEXT 'This port was created by'
       BYTE 0
       EVEN
       DATA 1*32,>7100
       TEXT 'Greg Priglmeier.'
       BYTE 0
       EVEN
       DATA 3*32,0
       TEXT 'Greg'
       BYTE >27
       TEXT 's first computer was a'
       BYTE 0
       EVEN
       DATA 4*32,0
       TEXT 'TI-99/4A. It was amazing.'
       BYTE 0
       EVEN
       DATA 5*32,0
       TEXT 'His school had Apple ]['
       BYTE 0
       EVEN
       DATA 6*32,0
       TEXT 'computers, where he loved'
       BYTE 0
       EVEN
       DATA 7*32,0
       TEXT 'playing Beyond Castle'
       BYTE 0
       EVEN
       DATA 8*32,0
       TEXT 'Wolfenstein.'
       BYTE 0
       EVEN
       DATA 10*32,0
       TEXT 'This port is a tribute to'
       BYTE 0
       EVEN
       DATA 11*32,>7100
       TEXT 'Silas S. Warner'
       BYTE 0
       EVEN
       DATA 11*32+15,0
       TEXT ' (1949-2004).'
       BYTE 0
       EVEN
       DATA 13*32,0
       TEXT 'The American game programmer who'
       BYTE 0
       EVEN
       DATA 14*32,0
       TEXT 'created the original'
       BYTE 0
       EVEN
       DATA 15*32,>7100
       TEXT 'Castle Wolfenstein'
       BYTE 0
       EVEN
       DATA 15*32+18,0
       TEXT ' in 1981 for'
       BYTE 0
       EVEN
       DATA 16*32,0
       TEXT 'the Apple II, followed by Beyond'
       BYTE 0
       EVEN
       DATA 17*32,0
       TEXT 'Castle Wolfenstein in 1984.'
       BYTE 0
       EVEN
       DATA 23*32+9,>7100
       TEXT 'Press any key'
       BYTE 0
       EVEN
       DATA -1
